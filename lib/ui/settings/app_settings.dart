import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'package:chessdex/i18n/i18n.dart';
import 'package:chessdex/i18n/notation.dart';
import 'package:chessdex/ui/feedback/feedback_settings.dart';
import 'package:chessdex/ui/feedback/feedback_system.dart';

/// Player preferences that change presentation only (never game rules).
/// Sound levels live in [FeedbackSettings]; this persists them together.
class AppSettings extends ChangeNotifier {
  AppSettings._();

  static final AppSettings instance = AppSettings._();

  static const _fileName = 'settings.json';

  bool showCoordinates = true;
  bool showLegalMoves = true;
  bool animatePieces = true;
  bool boardEffects = true;

  /// Draw / resign need a second press.
  bool confirmActions = true;

  /// Grade coins (!!, ?, …) and tactic call-outs (FORK!, PIN!) on the board.
  bool moveGrades = true;

  /// Small blue markers on the squares the active objectives point at.
  bool objectiveMarks = true;

  /// Accuracy letter next to the material bar.
  bool positionGrade = true;

  /// Backseat coach for new games ([CoachId] name), or 'none'.
  String coach = 'ruth';

  /// Practice opponent ([PracticeOpponent] name).
  String opponent = 'tommy';

  /// Whether to offer the Agnes AI key prompt when the coach picker shows:
  /// 'ask' (not answered yet), 'later' (ask again next launch) or 'never'.
  String agnesPrompt = 'ask';

  /// [AppLanguage.code], or 'system' to follow the device.
  String language = 'system';

  /// Moves in the language's piece letters (French and Spanish Cf3,
  /// Spanish Ab5, Russian Кf3) or
  /// English letters everywhere.
  bool localNotation = true;

  /// Practice opponents in Maia-2's range move with its human-move model
  /// once it is downloaded.
  bool humanEngine = true;

  /// The home screen is the pixel town map instead of the classic menu.
  bool townMap = false;

  AppLanguage get appLanguage =>
      AppLanguage.byCode(language) ?? AppLanguage.fromSystem();

  bool _persist = false;

  FeedbackSettings get _sound => FeedbackSystem.instance.settings;

  void update({
    bool? showCoordinates,
    bool? showLegalMoves,
    bool? animatePieces,
    bool? boardEffects,
    bool? confirmActions,
    bool? moveGrades,
    bool? objectiveMarks,
    bool? positionGrade,
    String? coach,
    String? opponent,
    String? agnesPrompt,
    String? language,
    bool? localNotation,
    bool? humanEngine,
    bool? townMap,
  }) {
    final relang = language != null && language != this.language;
    this.showCoordinates = showCoordinates ?? this.showCoordinates;
    this.showLegalMoves = showLegalMoves ?? this.showLegalMoves;
    this.animatePieces = animatePieces ?? this.animatePieces;
    this.boardEffects = boardEffects ?? this.boardEffects;
    this.confirmActions = confirmActions ?? this.confirmActions;
    this.moveGrades = moveGrades ?? this.moveGrades;
    this.objectiveMarks = objectiveMarks ?? this.objectiveMarks;
    this.positionGrade = positionGrade ?? this.positionGrade;
    this.coach = coach ?? this.coach;
    this.opponent = opponent ?? this.opponent;
    this.agnesPrompt = agnesPrompt ?? this.agnesPrompt;
    this.language = language ?? this.language;
    this.localNotation = localNotation ?? this.localNotation;
    this.humanEngine = humanEngine ?? this.humanEngine;
    this.townMap = townMap ?? this.townMap;
    Notation.local = this.localNotation;
    notifyListeners();
    _save();
    if (relang) unawaited(I18n.instance.use(appLanguage));
  }

  /// Reads the file and starts persisting changes. Safe to skip (tests).
  Future<void> load() async {
    try {
      final file = await _file();
      if (await file.exists()) {
        final m = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
        showCoordinates = m['showCoordinates'] as bool? ?? showCoordinates;
        showLegalMoves = m['showLegalMoves'] as bool? ?? showLegalMoves;
        animatePieces = m['animatePieces'] as bool? ?? animatePieces;
        boardEffects = m['boardEffects'] as bool? ?? boardEffects;
        confirmActions = m['confirmActions'] as bool? ?? confirmActions;
        moveGrades = m['moveGrades'] as bool? ?? moveGrades;
        objectiveMarks = m['objectiveMarks'] as bool? ?? objectiveMarks;
        positionGrade = m['positionGrade'] as bool? ?? positionGrade;
        coach = m['coach'] as String? ?? coach;
        opponent = m['opponent'] as String? ?? opponent;
        agnesPrompt = m['agnesPrompt'] as String? ?? agnesPrompt;
        language = m['language'] as String? ?? language;
        localNotation = m['localNotation'] as bool? ?? localNotation;
        humanEngine = m['humanEngine'] as bool? ?? humanEngine;
        townMap = m['townMap'] as bool? ?? townMap;
        Notation.local = localNotation;
        final s = m['sound'] as Map<String, dynamic>? ?? const {};
        _sound.update(
          sfxEnabled: s['enabled'] as bool?,
          musicEnabled: s['music'] as bool?,
          musicVolume: (s['musicVolume'] as num?)?.toDouble(),
          masterVolume: (s['master'] as num?)?.toDouble(),
          gameVolume: (s['game'] as num?)?.toDouble(),
          actionVolume: (s['ui'] as num?)?.toDouble(),
        );
      }
      _persist = true;
      _sound.addListener(_save);
      notifyListeners();
    } catch (e) {
      debugPrint('settings load failed: $e');
    }
  }

  Future<void> _save() async {
    if (!_persist) return;
    try {
      final file = await _file();
      await file.parent.create(recursive: true);
      await file.writeAsString(
        jsonEncode({
          'showCoordinates': showCoordinates,
          'showLegalMoves': showLegalMoves,
          'animatePieces': animatePieces,
          'boardEffects': boardEffects,
          'confirmActions': confirmActions,
          'moveGrades': moveGrades,
          'objectiveMarks': objectiveMarks,
          'positionGrade': positionGrade,
          'coach': coach,
          'opponent': opponent,
          'agnesPrompt': agnesPrompt,
          'language': language,
          'localNotation': localNotation,
          'humanEngine': humanEngine,
          'townMap': townMap,
          'sound': {
            'enabled': _sound.sfxEnabled,
            'music': _sound.musicEnabled,
            'musicVolume': _sound.musicVolume,
            'master': _sound.masterVolume,
            'game': _sound.gameVolume,
            'ui': _sound.actionVolume,
          },
        }),
      );
    } catch (e) {
      debugPrint('settings save failed: $e');
    }
  }

  Future<File> _file() async {
    final dir = await getApplicationSupportDirectory();
    return File(p.join(dir.path, 'chessdex', _fileName));
  }
}
