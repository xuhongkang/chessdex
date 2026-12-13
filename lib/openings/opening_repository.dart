import 'dart:convert';

import 'package:chess/chess.dart' as ch;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import 'package:chessdex/objectives/models.dart';

/// Bump when [assets/openings/eco.json] or tags overlay changes so installs re-seed.
const int kOpeningsAssetVersion = 3;

/// What a book card stands for: a sound book move, a well-known trap move
/// (a mistake to study, not play), or the reply that punishes one.
enum BookRole { book, trap, punish }

class OpeningCard {
  const OpeningCard({
    required this.eco,
    required this.name,
    required this.moveSan,
    required this.uci,
    this.tags = const [],
    this.trap,
    this.path = '',
    this.starred = false,
    this.role = BookRole.book,
    this.share = 0,
  });

  final String eco;
  final String name;
  final String moveSan;
  final String uci;
  final List<OpeningTag> tags;
  final OpeningTrap? trap;

  /// Space-joined UCI path of the position after this move (star key).
  final String path;
  final bool starred;
  final BookRole role;

  /// Masters' share of this move from the position, in tenths of a percent.
  final int share;

  /// Flagged by a trap: a risky book line or a trap move itself.
  bool get isTrap => trap != null && role != BookRole.punish;

  /// The move that falls into a known trap.
  bool get isMistake => role == BookRole.trap;

  /// The move that springs the trap ("caught ya").
  bool get isPunish => role == BookRole.punish;

  /// Counts as opening theory (trap moves don't).
  bool get isBook => role != BookRole.trap;

  OpeningCard as(BookRole role, OpeningTrap trap) => OpeningCard(
    eco: eco,
    name: name,
    moveSan: moveSan,
    uci: uci,
    tags: tags,
    trap: trap,
    path: path,
    starred: starred,
    role: role,
    share: share,
  );
}

class OpeningLine {
  const OpeningLine({
    required this.eco,
    required this.name,
    required this.moves,
    required this.uci,
    this.tags = const [],
    this.trap,
  });

  final String eco;
  final String name;
  final List<String> moves;
  final List<String> uci;
  final List<OpeningTag> tags;
  final OpeningTrap? trap;
}

class _TreeMove {
  const _TreeMove(this.uci, this.san, this.share);
  final String uci;
  final String san;
  final int share;
}

class _TreeTrap {
  const _TreeTrap({required this.trap, required this.san, required this.mined});
  final OpeningTrap trap;
  final String san;

  /// Found by the poisoned-capture search rather than a known trap name.
  final bool mined;
}

class _OverlayEntry {
  const _OverlayEntry({required this.tags, this.trap});
  final List<OpeningTag> tags;
  final OpeningTrap? trap;
}

class OpeningRepository {
  Database? _db;
  List<OpeningLine> _lines = [];

  /// Named book lines through each path: how much theory sits under a
  /// move, used as the popularity fallback.
  Map<String, int> _depthWeight = {};

  /// Curated move shares for the busiest early positions
  /// (assets/openings/popularity.json). Never shown to the player.
  Map<String, Map<String, int>> _prior = {};

  /// UCI path ("e2e4 e7e5 …") → overlay metadata.
  Map<String, _OverlayEntry> _overlay = {};

  /// Position key → sound moves masters play there (book_tree.json).
  Map<String, List<_TreeMove>> _tree = {};

  /// Position key → trap move → the trap it falls into.
  Map<String, Map<String, _TreeTrap>> _trapMoves = {};

  /// Position key → punishing reply → the trap it springs.
  Map<String, Map<String, _TreeTrap>> _punishMoves = {};

  final Map<String, String?> _keys = {};

  /// UCI path → generated plan tags for every book position.
  Map<String, PlanInfo> _plans = {};

  /// Every named book line (for browsing).
  List<OpeningLine> get lines => List.unmodifiable(_lines);

  /// Named lines whose name (or ECO code) contains every word of [query],
  /// shortest first so the main line of a family leads.
  List<OpeningLine> search(String query, {int limit = 30}) {
    final words = query
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.isEmpty) return const [];
    final hits = _lines.where((l) {
      final hay = '${l.name} ${l.eco}'.toLowerCase();
      return words.every(hay.contains);
    }).toList()..sort((a, b) => a.uci.length.compareTo(b.uci.length));
    return hits.take(limit).toList();
  }

  Future<void> init() async {
    await _loadOverlay();
    await loadPlans();
    await _loadTree();

    final dir = await getApplicationSupportDirectory();
    final dbPath = p.join(dir.path, 'chessdex_openings.db');
    _db = await openDatabase(
      dbPath,
      version: 3,
      onCreate: (db, version) async {
        await _createSchema(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        await db.execute('DROP TABLE IF EXISTS openings');
        await db.execute('DROP TABLE IF EXISTS meta');
        await _createSchema(db);
      },
    );

    final seededVersion =
        Sqflite.firstIntValue(
          await _db!.rawQuery(
            "SELECT CAST(value AS INTEGER) FROM meta WHERE key = 'asset_version'",
          ),
        ) ??
        0;
    final count =
        Sqflite.firstIntValue(
          await _db!.rawQuery('SELECT COUNT(*) FROM openings'),
        ) ??
        0;

    if (count == 0 || seededVersion != kOpeningsAssetVersion) {
      await _db!.delete('openings');
      await _seedFromAsset();
      await _db!.insert('meta', {
        'key': 'asset_version',
        'value': '$kOpeningsAssetVersion',
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }
    await _loadCache();
    await _loadPopularity();
  }

  Future<void> _createSchema(Database db) async {
    await db.execute('''
      CREATE TABLE openings (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        eco TEXT NOT NULL,
        name TEXT NOT NULL,
        moves_json TEXT NOT NULL,
        uci_json TEXT NOT NULL,
        depth INTEGER NOT NULL
      )
    ''');
    await db.execute('CREATE INDEX idx_openings_depth ON openings(depth)');
    await db.execute('''
      CREATE TABLE meta (
        key TEXT PRIMARY KEY NOT NULL,
        value TEXT NOT NULL
      )
    ''');
  }

  Future<void> _loadOverlay() async {
    try {
      final raw = await rootBundle.loadString(
        'assets/openings/tags_overlay.json',
      );
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final entries = <String, _OverlayEntry>{};
      for (final e in map.entries) {
        final body = e.value as Map<String, dynamic>;
        final tags = <OpeningTag>[
          for (final t in (body['tags'] as List<dynamic>? ?? const []))
            if (OpeningTag.tryParse(t.toString()) != null)
              OpeningTag.tryParse(t.toString())!,
        ];
        OpeningTrap? trap;
        final trapJson = body['trap'];
        if (trapJson is Map<String, dynamic>) {
          trap = OpeningTrap.fromJson(trapJson);
        }
        entries[_normalizePath(e.key)] = _OverlayEntry(tags: tags, trap: trap);
      }
      _overlay = entries;
    } catch (_) {
      _overlay = {};
    }
  }

  /// Loads assets/openings/opening_plans.json. Safe to call alone (tests).
  Future<void> loadPlans() async {
    try {
      final raw = await rootBundle.loadString(
        'assets/openings/opening_plans.json',
      );
      final map = jsonDecode(raw) as Map<String, dynamic>;
      _plans = {
        for (final e in map.entries)
          e.key: _parsePlan(e.value as List<dynamic>),
      };
    } catch (_) {
      _plans = {};
    }
  }

  static PlanInfo _parsePlan(List<dynamic> v) => PlanInfo(
    white: OpeningPlan.tryParse(v[0] as String) ?? OpeningPlan.center,
    black: OpeningPlan.tryParse(v[1] as String) ?? OpeningPlan.center,
    structure: v[2] as String,
    why: v[3] as String,
    tags: [for (final t in v.skip(4)) ?OpeningTag.tryParse(t as String)],
  );

  /// Plan of the deepest book position along [uci] (null before move 1 or
  /// when nothing along the path is in the book).
  PlanInfo? planFor(List<String> uci) {
    for (var n = uci.length; n > 0; n--) {
      final hit = _plans[uci.sublist(0, n).join(' ')];
      if (hit != null) return hit;
    }
    return null;
  }

  /// Plan the position would have after playing [nextUci].
  PlanInfo? planAfter(List<String> uci, String nextUci) =>
      planFor([...uci, nextUci]);

  String _normalizePath(String path) =>
      path.trim().split(RegExp(r'\s+')).where((s) => s.isNotEmpty).join(' ');

  _OverlayEntry? _resolveOverlay(List<String> uci) {
    // Longest matching prefix wins (switch points override parents).
    _OverlayEntry? best;
    var bestLen = -1;
    for (final e in _overlay.entries) {
      final parts = e.key.isEmpty ? <String>[] : e.key.split(' ');
      if (parts.length > uci.length) continue;
      var match = true;
      for (var i = 0; i < parts.length; i++) {
        if (parts[i] != uci[i]) {
          match = false;
          break;
        }
      }
      if (!match) continue;
      if (parts.length >= bestLen) {
        bestLen = parts.length;
        best = e.value;
      }
    }
    return best;
  }

  List<OpeningTag> tagsFor(List<String> uci) =>
      {...?planFor(uci)?.tags, ...?_resolveOverlay(uci)?.tags}.toList();

  OpeningTrap? trapFor(List<String> uci) =>
      _resolveOverlay(uci)?.trap ?? _fellInto(uci)?.trap;

  /// The tree trap whose trap move was the last move of [uci].
  _TreeTrap? _fellInto(List<String> uci) {
    if (uci.isEmpty) return null;
    final key = positionKey(uci.sublist(0, uci.length - 1));
    return key == null ? null : _trapMoves[key]?[uci.last];
  }

  /// Trap on a continuation one ply deeper than [uci], if any.
  OpeningTrap? trapAmongNext(List<String> uci) {
    for (final line in _lines) {
      if (line.uci.length != uci.length + 1) continue;
      var match = true;
      for (var i = 0; i < uci.length; i++) {
        if (line.uci[i] != uci[i]) {
          match = false;
          break;
        }
      }
      if (!match) continue;
      final trap = line.trap ?? _resolveOverlay(line.uci)?.trap;
      if (trap != null) return trap;
    }
    final key = positionKey(uci);
    for (final t in _trapMoves[key]?.values ?? const <_TreeTrap>[]) {
      if (!t.mined) return t.trap;
    }
    return null;
  }

  /// Board key for the position after [uci]: placement, side to move and
  /// castling, so transpositions share their book moves.
  String? positionKey(List<String> uci) {
    final path = uci.join(' ');
    if (_keys.containsKey(path)) return _keys[path];
    if (_keys.length > 4096) _keys.clear();
    return _keys[path] = _keyOf(uci);
  }

  static String? _keyOf(List<String> uci) {
    final board = ch.Chess();
    for (final u in uci) {
      if (u.length < 4) return null;
      final ok = board.move({
        'from': u.substring(0, 2),
        'to': u.substring(2, 4),
        if (u.length > 4) 'promotion': u[4],
      });
      if (!ok) return null;
    }
    return board.fen.split(' ').take(3).join(' ');
  }

  Future<void> _loadTree() async {
    try {
      final raw = await rootBundle.loadString('assets/openings/book_tree.json');
      final body = jsonDecode(raw) as Map<String, dynamic>;
      _tree = {
        for (final e in (body['moves'] as Map<String, dynamic>).entries)
          e.key: [
            for (final m in e.value as List<dynamic>)
              _TreeMove(m[0] as String, m[1] as String, (m[2] as num).toInt()),
          ],
      };
      final traps = <String, Map<String, _TreeTrap>>{};
      final punish = <String, Map<String, _TreeTrap>>{};
      for (final t in body['traps'] as List<dynamic>) {
        final map = t as Map<String, dynamic>;
        final trap = OpeningTrap(
          forSide: map['victim'] as String,
          rationale: map['rationale'] as String,
          severity: TrapSeverity.avoid,
          name: map['name'] as String,
        );
        final mined = map['mined'] == true;
        final at = map['trap'] as List<dynamic>;
        final reply = map['punish'] as List<dynamic>;
        (traps[at[0] as String] ??= {})[at[1] as String] = _TreeTrap(
          trap: trap,
          san: at[2] as String,
          mined: mined,
        );
        (punish[reply[0] as String] ??= {})[reply[1] as String] = _TreeTrap(
          trap: trap,
          san: reply[2] as String,
          mined: mined,
        );
      }
      _trapMoves = traps;
      _punishMoves = punish;
    } catch (_) {
      _tree = {};
      _trapMoves = {};
      _punishMoves = {};
    }
  }

  /// Loads book, overlay and plans straight from the bundled JSON, without
  /// SQLite (unit and widget tests).
  @visibleForTesting
  Future<void> initFromAssets() async {
    await _loadOverlay();
    await loadPlans();
    await _loadTree();
    await _loadPopularity();
    final raw = await rootBundle.loadString('assets/openings/eco.json');
    _lines =
        [
          for (final item in jsonDecode(raw) as List<dynamic>)
            if (item case final Map<String, dynamic> map)
              _lineFrom(
                map['eco'] as String,
                map['name'] as String,
                [for (final m in map['moves'] as List<dynamic>) m.toString()],
                [for (final u in map['uci'] as List<dynamic>) u.toString()],
              ),
        ]..sort((a, b) {
          final d = a.uci.length.compareTo(b.uci.length);
          return d != 0 ? d : a.name.compareTo(b.name);
        });
    _indexWeights();
  }

  OpeningLine _lineFrom(
    String eco,
    String name,
    List<String> moves,
    List<String> uci,
  ) {
    final overlay = _resolveOverlay(uci);
    return OpeningLine(
      eco: eco,
      name: name,
      moves: moves,
      uci: uci,
      tags: overlay?.tags ?? const [],
      trap: overlay?.trap,
    );
  }

  Future<void> _seedFromAsset() async {
    final raw = await rootBundle.loadString('assets/openings/eco.json');
    final list = jsonDecode(raw) as List<dynamic>;
    final batch = _db!.batch();
    for (final item in list) {
      final map = item as Map<String, dynamic>;
      final moves = (map['moves'] as List<dynamic>)
          .map((e) => e.toString())
          .toList();
      final uci = (map['uci'] as List<dynamic>)
          .map((e) => e.toString())
          .toList();
      batch.insert('openings', {
        'eco': map['eco'],
        'name': map['name'],
        'moves_json': jsonEncode(moves),
        'uci_json': jsonEncode(uci),
        'depth': uci.length,
      });
    }
    await batch.commit(noResult: true);
  }

  Future<void> _loadCache() async {
    final rows = await _db!.query('openings', orderBy: 'depth ASC, name ASC');
    _lines = [
      for (final r in rows)
        _lineFrom(
          r['eco'] as String,
          r['name'] as String,
          [
            for (final m in jsonDecode(r['moves_json'] as String) as List)
              m.toString(),
          ],
          [
            for (final u in jsonDecode(r['uci_json'] as String) as List)
              u.toString(),
          ],
        ),
    ];
    _indexWeights();
  }

  /// Next-move cards: sound moves masters play here plus named book lines,
  /// most popular first ([starred] paths jump the queue). A reply that
  /// punishes a known trap leads; trap moves themselves come last.
  ///
  /// Where the masters tree covers the position, named lines it doesn't
  /// list are rare or unsound and drop out (unless flagged as a trap or
  /// starred).
  List<OpeningCard> nextMoves(
    List<String> currentUci, {
    Set<String> starred = const {},
  }) {
    final depth = currentUci.length;
    final position = currentUci.join(' ');
    final key = positionKey(currentUci);
    final tree = key == null ? null : _tree[key];
    final shares = {
      for (final m in tree ?? const <_TreeMove>[]) m.uci: m.share,
    };
    final byUci = <String, OpeningCard>{};

    for (final line in _lines) {
      if (line.uci.length <= depth) continue;
      var matches = true;
      for (var i = 0; i < depth; i++) {
        if (line.uci[i] != currentUci[i]) {
          matches = false;
          break;
        }
      }
      if (!matches) continue;
      final nextUci = line.uci[depth];
      if (byUci.containsKey(nextUci)) continue;
      final path = [...currentUci, nextUci];
      final pathKey = path.join(' ');
      final overlay = _resolveOverlay(path);
      final trap =
          overlay?.trap ?? (line.uci.length == path.length ? line.trap : null);
      if (tree != null &&
          !shares.containsKey(nextUci) &&
          trap == null &&
          !starred.contains(pathKey)) {
        continue;
      }
      byUci[nextUci] = OpeningCard(
        eco: line.eco,
        name: line.name,
        moveSan: depth < line.moves.length ? line.moves[depth] : nextUci,
        uci: nextUci,
        tags: overlay?.tags ?? line.tags,
        trap: trap,
        path: pathKey,
        starred: starred.contains(pathKey),
        share: shares[nextUci] ?? 0,
      );
    }

    for (final m in tree ?? const <_TreeMove>[]) {
      if (byUci.containsKey(m.uci)) continue;
      byUci[m.uci] = _treeCard(currentUci, m.uci, m.san, starred, m.share);
    }
    for (final e in (_punishMoves[key] ?? const {}).entries) {
      final card =
          byUci[e.key] ?? _treeCard(currentUci, e.key, e.value.san, starred, 0);
      byUci[e.key] = card.as(BookRole.punish, e.value.trap);
    }
    for (final e in (_trapMoves[key] ?? const {}).entries) {
      final card =
          byUci[e.key] ?? _treeCard(currentUci, e.key, e.value.san, starred, 0);
      byUci[e.key] = card.as(BookRole.trap, e.value.trap);
    }

    int rank(OpeningCard a, OpeningCard b) {
      if (a.role != b.role) {
        if (a.isPunish || b.isMistake) return -1;
        if (b.isPunish || a.isMistake) return 1;
      }
      if (a.starred != b.starred) return a.starred ? -1 : 1;
      final pa = _popularity(position, a);
      final pb = _popularity(position, b);
      for (var i = 0; i < pa.length; i++) {
        if (pa[i] != pb[i]) return pb[i].compareTo(pa[i]);
      }
      return 0;
    }

    return byUci.values.toList()..sort(rank);
  }

  OpeningCard _treeCard(
    List<String> currentUci,
    String uci,
    String san,
    Set<String> starred,
    int share,
  ) {
    final path = [...currentUci, uci];
    final pathKey = path.join(' ');
    final named = deepestLine(path);
    return OpeningCard(
      eco: named?.eco ?? '',
      name: named?.name ?? '',
      moveSan: san,
      uci: uci,
      tags: _resolveOverlay(path)?.tags ?? const [],
      path: pathKey,
      starred: starred.contains(pathKey),
      share: share,
    );
  }

  Future<void> _loadPopularity() async {
    try {
      final raw = await rootBundle.loadString(
        'assets/openings/popularity.json',
      );
      _prior = {
        for (final e in (jsonDecode(raw) as Map<String, dynamic>).entries)
          e.key: {
            for (final m in (e.value as Map<String, dynamic>).entries)
              m.key: (m.value as num).toInt(),
          },
      };
    } catch (_) {
      _prior = {};
    }
  }

  void _indexWeights() {
    final w = <String, int>{};
    for (final line in _lines) {
      var key = '';
      for (final u in line.uci) {
        key = key.isEmpty ? u : '$key $u';
        w[key] = (w[key] ?? 0) + 1;
      }
    }
    _depthWeight = w;
  }

  /// Sort key for a book move from [position]: curated share first, then
  /// how often masters play it, then the amount of theory under it.
  List<int> _popularity(String position, OpeningCard card) {
    final path = position.isEmpty ? card.uci : '$position ${card.uci}';
    return [
      _prior[position]?[card.uci] ?? 0,
      card.share,
      _depthWeight[path] ?? 0,
    ];
  }

  /// Deepest named book position the game passed through.
  OpeningLine? deepestLine(List<String> uci) {
    OpeningLine? best;
    for (final line in _lines) {
      if (line.uci.isEmpty || line.uci.length > uci.length) continue;
      if (best != null && line.uci.length <= best.uci.length) continue;
      var matches = true;
      for (var i = 0; i < line.uci.length; i++) {
        if (line.uci[i] != uci[i]) {
          matches = false;
          break;
        }
      }
      if (matches) best = line;
    }
    return best;
  }

  OpeningLine? currentLine(List<String> currentUci) {
    OpeningLine? best;
    for (final line in _lines) {
      if (line.uci.length < currentUci.length) continue;
      var matches = true;
      for (var i = 0; i < currentUci.length; i++) {
        if (line.uci[i] != currentUci[i]) {
          matches = false;
          break;
        }
      }
      if (!matches) continue;
      if (best == null || line.uci.length < best.uci.length) {
        if (line.uci.length == currentUci.length) {
          final overlay = _resolveOverlay(currentUci);
          return OpeningLine(
            eco: line.eco,
            name: line.name,
            moves: line.moves,
            uci: line.uci,
            tags: overlay?.tags ?? line.tags,
            trap: overlay?.trap ?? line.trap,
          );
        }
        best = line;
      }
    }
    if (best == null) return null;
    final overlay = _resolveOverlay(currentUci);
    return OpeningLine(
      eco: best.eco,
      name: best.name,
      moves: best.moves,
      uci: best.uci,
      tags: overlay?.tags ?? best.tags,
      trap: overlay?.trap ?? best.trap,
    );
  }
}
