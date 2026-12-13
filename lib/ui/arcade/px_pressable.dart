import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'package:chessdex/ui/feedback/feedback_intent.dart';
import 'package:chessdex/ui/feedback/feedback_system.dart';
import 'package:chessdex/ui/theme/app_motion.dart';

class PxPressState {
  const PxPressState({
    required this.hovered,
    required this.pressed,
    required this.focused,
    required this.enabled,
  });

  final bool hovered;
  final bool pressed;
  final bool focused;
  final bool enabled;

  /// Pointer over it or keyboard focus on it.
  bool get active => enabled && (hovered || focused);
}

/// Shared interaction core for every kit control: hover/press/focus state,
/// Enter/Space activation, hand cursor, and built-in feedback sounds.
class PxPressable extends StatefulWidget {
  const PxPressable({
    super.key,
    required this.builder,
    required this.onPressed,
    this.enabled = true,
    this.focusNode,
    this.autofocus = false,
    this.tooltip,
    this.pressIntent = FeedbackIntent.uiPress,
    this.focusOnHover = false,
  });

  final Widget Function(BuildContext context, PxPressState state) builder;
  final VoidCallback? onPressed;
  final bool enabled;
  final FocusNode? focusNode;
  final bool autofocus;
  final String? tooltip;
  final FeedbackIntent? pressIntent;

  /// Arcade-menu behavior: hovering moves keyboard focus here, so mouse and
  /// arrow keys drive one shared cursor. Don't use next to text fields.
  final bool focusOnHover;

  @override
  State<PxPressable> createState() => _PxPressableState();
}

class _PxPressableState extends State<PxPressable> {
  bool _hover = false;
  bool _down = false;
  bool _focus = false;
  FocusNode? _ownNode;

  FocusNode get _node =>
      widget.focusNode ?? (_ownNode ??= FocusNode(debugLabel: 'PxPressable'));

  /// Keeps keyboard focus when the parent swaps the node in or out (a pick
  /// moving its focus handle to the newly picked tile).
  @override
  void didUpdateWidget(PxPressable old) {
    super.didUpdateWidget(old);
    final was = old.focusNode ?? _ownNode;
    if (was != null && was != _node && was.hasPrimaryFocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _node.requestFocus();
      });
    }
  }

  @override
  void dispose() {
    _ownNode?.dispose();
    super.dispose();
  }

  bool get _enabled => widget.enabled && widget.onPressed != null;

  void _fire() {
    if (!_enabled) return;
    final intent = widget.pressIntent;
    if (intent != null) FeedbackSystem.instance.emit(intent);
    widget.onPressed!();
  }

  void _keyFire() {
    if (!_enabled) return;
    setState(() => _down = true);
    _fire();
    Timer(AppMotion.normal, () {
      if (mounted) setState(() => _down = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = PxPressState(
      hovered: _hover,
      pressed: _down,
      focused: _focus,
      enabled: _enabled,
    );
    Widget child = FocusableActionDetector(
      enabled: _enabled,
      focusNode: _node,
      autofocus: widget.autofocus,
      mouseCursor: _enabled
          ? SystemMouseCursors.click
          : SystemMouseCursors.basic,
      shortcuts: const {
        SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
        SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
      },
      actions: {
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            _keyFire();
            return null;
          },
        ),
      },
      onShowHoverHighlight: (v) {
        if (v && _enabled && !_hover) {
          if (widget.focusOnHover) {
            _node.requestFocus();
          } else {
            FeedbackSystem.instance.emit(FeedbackIntent.uiHover);
          }
        }
        setState(() => _hover = v);
      },
      onFocusChange: (v) {
        if (v && _enabled && !_focus) {
          FeedbackSystem.instance.emit(
            widget.focusOnHover ? FeedbackIntent.uiHover : FeedbackIntent.tick,
          );
        }
        setState(() => _focus = v);
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: _enabled ? (_) => setState(() => _down = true) : null,
        onTapCancel: () => setState(() => _down = false),
        onTapUp: _enabled
            ? (_) {
                setState(() => _down = false);
                _fire();
              }
            : null,
        child: widget.builder(context, state),
      ),
    );
    if (widget.tooltip != null) {
      child = Tooltip(message: widget.tooltip!, child: child);
    }
    return child;
  }
}

/// Toggles [child] on and off at the classic terminal-cursor rate.
class PxBlink extends StatefulWidget {
  const PxBlink({super.key, required this.child, this.enabled = true});

  final Widget child;
  final bool enabled;

  @override
  State<PxBlink> createState() => _PxBlinkState();
}

class _PxBlinkState extends State<PxBlink> {
  Timer? _timer;
  bool _on = true;

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(covariant PxBlink oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.enabled != widget.enabled) _sync();
  }

  void _sync() {
    _timer?.cancel();
    _on = true;
    if (!widget.enabled) return;
    _timer = Timer.periodic(AppMotion.blink, (_) {
      if (mounted) setState(() => _on = !_on);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      Visibility.maintain(visible: _on, child: widget.child);
}
