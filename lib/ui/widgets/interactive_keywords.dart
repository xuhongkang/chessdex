import 'package:material_ui/material_ui.dart';

import 'package:chessdex/game/game_session.dart';
import 'package:chessdex/keywords/keyword_definition.dart';
import 'package:chessdex/keywords/keyword_overlay.dart';
import 'package:chessdex/keywords/keyword_registry.dart';
import 'package:chessdex/ui/feedback/feedback_intent.dart';
import 'package:chessdex/ui/feedback/feedback_system.dart';
import 'package:chessdex/ui/theme/app_type.dart';

/// Inline bold keywords. Hover-only gloss + board theatre.
///
/// Pure [TextSpan]s (no [WidgetSpan]) so keywords share the exact same
/// baseline / line metrics as surrounding copy.
class InteractiveKeywordText extends StatefulWidget {
  const InteractiveKeywordText({
    super.key,
    required this.text,
    this.session,
    this.baseStyle,
    this.allowDemo = true,
  });

  final String text;
  final GameSession? session;
  final TextStyle? baseStyle;

  /// Keyword hover may wipe the board for teaching demos. Objective-row
  /// aggregation passes false via [KeywordRegistry.highlightOnlyFromText];
  /// nested keyword chips inside an objective keep this true so each word
  /// can still teach itself.
  final bool allowDemo;

  @override
  State<InteractiveKeywordText> createState() => _InteractiveKeywordTextState();
}

class _InteractiveKeywordTextState extends State<InteractiveKeywordText> {
  String? _litToken;
  String? _engagedOwner;

  TextStyle get _base =>
      widget.baseStyle ?? AppType.bodySecondary(size: AppType.body);

  @override
  void dispose() {
    _clearEngaged();
    super.dispose();
  }

  void _engage(KeywordDefinition def, String token, Offset globalPos) {
    _clearEngaged();
    _engagedOwner = 'keyword:${def.id}';
    FeedbackSystem.instance.emit(FeedbackIntent.keywordHover);

    final style = AppType.keyword(base: _base, lit: true);
    final tp = TextPainter(
      text: TextSpan(text: token, style: style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final anchor = Rect.fromLTWH(
      globalPos.dx,
      globalPos.dy - tp.height,
      tp.width,
      tp.height,
    );

    KeywordOverlay.show(
      context: context,
      title: def.name,
      gloss: def.gloss,
      anchorGlobal: anchor,
    );

    final session = widget.session;
    if (session != null) {
      final effect = def.boardForContext(
        session.chess,
        allowDemo: widget.allowDemo,
      );
      if (effect.mode != KeywordBoardMode.none) {
        FeedbackSystem.instance.emit(FeedbackIntent.keywordBoardEngage);
        session.setKeywordEffect(effect, owner: _engagedOwner!);
      }
    }
  }

  void _clearEngaged() {
    final owner = _engagedOwner;
    if (owner == null) return;
    _engagedOwner = null;
    KeywordOverlay.hide();
    final session = widget.session;
    if (session != null) {
      FeedbackSystem.instance.emit(FeedbackIntent.keywordBoardClear);
      session.clearKeywordEffect(owner: owner);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(style: _base, children: _spans()),
      textHeightBehavior: const TextHeightBehavior(
        applyHeightToFirstAscent: false,
        applyHeightToLastDescent: false,
      ),
    );
  }

  List<InlineSpan> _spans() {
    final text = widget.text;
    final out = <InlineSpan>[];
    var at = 0;
    for (final m in KeywordRegistry.find(text)) {
      if (m.start > at) {
        out.add(TextSpan(text: text.substring(at, m.start), style: _base));
      }
      final core = text.substring(m.start, m.end);
      final def = m.def;
      out.add(
        TextSpan(
          text: core,
          style: AppType.keyword(base: _base, lit: _litToken == core),
          mouseCursor: SystemMouseCursors.basic,
          onEnter: (event) {
            setState(() => _litToken = core);
            _engage(def, core, event.position);
          },
          onExit: (_) {
            setState(() => _litToken = null);
            _clearEngaged();
          },
        ),
      );
      at = m.end;
    }
    if (at < text.length) {
      out.add(TextSpan(text: text.substring(at), style: _base));
    }
    return out;
  }
}
