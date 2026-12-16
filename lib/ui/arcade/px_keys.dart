import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'package:chessdex/ui/feedback/feedback_system.dart';
import 'package:chessdex/ui/theme/app_colors.dart';
import 'package:chessdex/ui/theme/app_type.dart';

/// App-wide keys. Neither letter starts a chess move, so both still work on
/// the board while moves are typed in notation.
abstract final class PxKeys {
  static const music = LogicalKeyboardKey.keyM;
  static const sound = LogicalKeyboardKey.keyV;
  static const back = LogicalKeyboardKey.escape;

  /// W A S D and the arrows move focus.
  static final directions = <LogicalKeyboardKey, TraversalDirection>{
    LogicalKeyboardKey.keyW: TraversalDirection.up,
    LogicalKeyboardKey.keyA: TraversalDirection.left,
    LogicalKeyboardKey.keyS: TraversalDirection.down,
    LogicalKeyboardKey.keyD: TraversalDirection.right,
    LogicalKeyboardKey.arrowUp: TraversalDirection.up,
    LogicalKeyboardKey.arrowLeft: TraversalDirection.left,
    LogicalKeyboardKey.arrowDown: TraversalDirection.down,
    LogicalKeyboardKey.arrowRight: TraversalDirection.right,
  };
}

/// Keyboard-only play for a whole screen: Esc goes back, WASD / arrows /
/// Tab move focus, Enter or Space presses, M and V toggle music and sound.
///
/// While a text field has focus the letters type and Esc only leaves the
/// field. The screen always holds focus somewhere, so keys work before the
/// first Tab.
class PxKeyScope extends StatefulWidget {
  const PxKeyScope({super.key, required this.child, this.onBack});

  final Widget child;
  final VoidCallback? onBack;

  @override
  State<PxKeyScope> createState() => _PxKeyScopeState();
}

class _PxKeyScopeState extends State<PxKeyScope> {
  final _node = FocusScopeNode(debugLabel: 'PxKeyScope');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _claim());
  }

  @override
  void dispose() {
    _node.dispose();
    super.dispose();
  }

  /// Takes focus when nothing on the screen has it. Being a scope, a field
  /// or button that autofocuses later still wins.
  void _claim() {
    if (!mounted) return;
    final primary = FocusManager.instance.primaryFocus;
    if (primary == null || primary is FocusScopeNode) _node.requestFocus();
  }

  static bool _typing(FocusNode? node) =>
      node?.context?.findAncestorWidgetOfExactType<EditableText>() != null;

  KeyEventResult _onKey(FocusNode _, KeyEvent e) {
    if (e is KeyUpEvent) return KeyEventResult.ignored;
    final key = e.logicalKey;
    final primary = FocusManager.instance.primaryFocus;

    if (_typing(primary)) {
      if (key != PxKeys.back || e is KeyRepeatEvent) {
        return KeyEventResult.ignored;
      }
      primary!.unfocus(disposition: UnfocusDisposition.scope);
      return KeyEventResult.handled;
    }

    if (key == PxKeys.back) {
      if (e is KeyRepeatEvent || widget.onBack == null) {
        return KeyEventResult.ignored;
      }
      widget.onBack!();
      return KeyEventResult.handled;
    }
    if (e is KeyDownEvent && key == PxKeys.music) {
      FeedbackSystem.instance.settings.toggleMusic();
      return KeyEventResult.handled;
    }
    if (e is KeyDownEvent && key == PxKeys.sound) {
      FeedbackSystem.instance.settings.toggleMute();
      return KeyEventResult.handled;
    }
    final dir = PxKeys.directions[key];
    if (dir == null) return KeyEventResult.ignored;
    if (primary == null || primary == _node || primary is FocusScopeNode) {
      _node.nextFocus();
      return KeyEventResult.handled;
    }
    primary.focusInDirection(dir);
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) =>
      FocusScope(node: _node, onKeyEvent: _onKey, child: widget.child);
}

/// Key hints in a centered row; each hint wraps as a whole.
class PxKeyHints extends StatelessWidget {
  const PxKeyHints(this.hints, {super.key});
  final List<String> hints;

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.center,
    spacing: 16,
    runSpacing: 6,
    children: [
      for (final hint in hints)
        Text(hint, style: AppType.label(color: AppColors.textSecondary)),
    ],
  );
}
