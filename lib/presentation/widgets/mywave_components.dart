import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/mywave_design_tokens.dart';
import '../../core/theme/mywave_motion.dart';
import '../../core/theme/mywave_tokens.dart';

/// Universal custom interactive surface replacing InkWell/Material ripples across MyWave.
/// Provides fluid scale feedback (110ms), hover tint, keyboard activation, accessible focus ring,
/// and full Semantics without any Material ripple or splash.
class MyWavePressable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final BorderRadius? borderRadius;
  final double pressScale;
  final bool enableHoverFill;
  final Color? hoverColor;
  final String? semanticLabel;
  final bool? semanticSelected;
  final bool semanticButton;
  final MouseCursor? cursor;
  final EdgeInsetsGeometry? padding;

  const MyWavePressable({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.borderRadius,
    this.pressScale = 0.975,
    this.enableHoverFill = true,
    this.hoverColor,
    this.semanticLabel,
    this.semanticSelected,
    this.semanticButton = true,
    this.cursor,
    this.padding,
  });

  @override
  State<MyWavePressable> createState() => _MyWavePressableState();
}

class _MyWavePressableState extends State<MyWavePressable> {
  bool _pressed = false;
  bool _hovered = false;
  bool _focused = false;

  bool get _enabled => widget.onTap != null || widget.onLongPress != null;

  void _triggerTap() {
    if (widget.onTap != null) {
      widget.onTap!();
    }
  }

  @override
  Widget build(BuildContext context) {
    final mw = context.mw;
    final reduce = MyWaveMotion.isReduced(context);
    final radius = widget.borderRadius ?? MyWaveRadius.allMd;
    final effectiveScale = (_pressed && _enabled && !reduce)
        ? widget.pressScale
        : 1.0;

    final overlayFill = !_enabled || !widget.enableHoverFill
        ? Colors.transparent
        : _pressed
        ? (widget.hoverColor ??
              (mw.isDark
                  ? Colors.white.withValues(alpha: MyWaveOpacity.pressedSurface)
                  : mw.action.withValues(alpha: 0.10)))
        : _hovered
        ? (widget.hoverColor ??
              (mw.isDark
                  ? Colors.white.withValues(alpha: MyWaveOpacity.hoverSurface)
                  : mw.action.withValues(alpha: 0.06)))
        : Colors.transparent;

    Widget content = AnimatedScale(
      scale: effectiveScale,
      duration: reduce ? MyWaveMotion.reduced : MyWaveMotion.press,
      curve: MyWaveMotion.easeOutFluid,
      child: AnimatedContainer(
        duration: reduce ? MyWaveMotion.reduced : MyWaveMotion.hover,
        curve: MyWaveMotion.easeOutFluid,
        padding: widget.padding,
        decoration: BoxDecoration(
          color: overlayFill,
          borderRadius: radius,
          border: _focused
              ? Border.all(
                  color: mw.action.withValues(alpha: 0.78),
                  width: 1.6,
                )
              : null,
        ),
        child: widget.child,
      ),
    );

    content = FocusableActionDetector(
      enabled: _enabled,
      mouseCursor:
          widget.cursor ??
          (_enabled ? SystemMouseCursors.click : SystemMouseCursors.basic),
      onShowHoverHighlight: (v) {
        if (_hovered != v) setState(() => _hovered = v);
      },
      onShowFocusHighlight: (v) {
        if (_focused != v) setState(() => _focused = v);
      },
      shortcuts: const <ShortcutActivator, Intent>{
        SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
        SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
      },
      actions: <Type, Action<Intent>>{
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            _triggerTap();
            return null;
          },
        ),
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: _enabled ? (_) => setState(() => _pressed = true) : null,
        onTapUp: _enabled ? (_) => setState(() => _pressed = false) : null,
        onTapCancel: _enabled ? () => setState(() => _pressed = false) : null,
        onTap: widget.onTap,
        onLongPress: widget.onLongPress,
        child: content,
      ),
    );

    if (widget.semanticLabel != null || widget.semanticSelected != null) {
      return Semantics(
        button: widget.semanticButton,
        enabled: _enabled,
        selected: widget.semanticSelected,
        label: widget.semanticLabel,
        child: content,
      );
    }
    return content;
  }
}

enum MyWaveButtonVariant { primary, secondary, ghost, danger, telegram }

/// Unified custom MyWave button replacing FilledButton, OutlinedButton, and TextButton.
class MyWaveActionButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final MyWaveButtonVariant variant;
  final Widget? leading;
  final bool loading;
  final double height;
  final double? minWidth;
  final BorderRadius? borderRadius;
  final EdgeInsetsGeometry padding;

  const MyWaveActionButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = MyWaveButtonVariant.primary,
    this.leading,
    this.loading = false,
    this.height = 48,
    this.minWidth,
    this.borderRadius,
    this.padding = const EdgeInsets.symmetric(horizontal: 20),
  });

  @override
  Widget build(BuildContext context) {
    final mw = context.mw;
    final enabled = onPressed != null && !loading;
    final radius = borderRadius ?? MyWaveRadius.allMd;

    final Color bg;
    final Color fg;
    final Color borderCol;

    switch (variant) {
      case MyWaveButtonVariant.primary:
        bg = enabled ? mw.action : mw.action.withValues(alpha: 0.35);
        fg = enabled ? mw.onAction : mw.onAction.withValues(alpha: 0.65);
        borderCol = Colors.transparent;
      case MyWaveButtonVariant.secondary:
        bg = mw.glassSurface;
        fg = enabled ? mw.textPrimary : mw.textSecondary;
        borderCol = mw.glassBorder;
      case MyWaveButtonVariant.ghost:
        bg = Colors.transparent;
        fg = enabled ? mw.textPrimary : mw.textSecondary;
        borderCol = Colors.transparent;
      case MyWaveButtonVariant.danger:
        bg = enabled ? mw.danger : mw.danger.withValues(alpha: 0.35);
        fg = mw.isDark ? const Color(0xFF1F070A) : Colors.white;
        borderCol = Colors.transparent;
      case MyWaveButtonVariant.telegram:
        // Official Telegram brand blue (#2AABEE -> #229ED9)
        bg = enabled
            ? const Color(0xFF2AABEE)
            : const Color(0xFF2AABEE).withValues(alpha: 0.45);
        fg = Colors.white;
        borderCol = Colors.white.withValues(alpha: 0.18);
    }

    return MyWavePressable(
      onTap: enabled ? onPressed : null,
      borderRadius: radius,
      pressScale: 0.97,
      enableHoverFill: variant == MyWaveButtonVariant.ghost ||
          variant == MyWaveButtonVariant.secondary,
      semanticLabel: label,
      child: AnimatedContainer(
        duration: MyWaveMotion.resolve(context, MyWaveMotion.micro),
        curve: MyWaveMotion.easeOutFluid,
        constraints: BoxConstraints(
          minHeight: height,
          minWidth: minWidth ?? 0,
        ),
        padding: padding,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: radius,
          border: borderCol == Colors.transparent
              ? null
              : Border.all(color: borderCol, width: 1),
          boxShadow: variant == MyWaveButtonVariant.telegram && enabled
              ? [
                  BoxShadow(
                    color: const Color(0xFF2AABEE).withValues(alpha: 0.30),
                    blurRadius: 22,
                    offset: const Offset(0, 8),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (loading) ...[
              MyWaveLoader(size: 18, color: fg, strokeWidth: 2.2),
              const SizedBox(width: 10),
            ] else if (leading != null) ...[
              leading!,
              const SizedBox(width: 10),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: fg,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.1,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Custom circular/rounded icon button replacing Material IconButton.
class MyWaveCircleIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final String semanticLabel;
  final double size;
  final double iconSize;
  final Color? backgroundColor;
  final Color? iconColor;
  final Color? borderColor;

  const MyWaveCircleIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    required this.semanticLabel,
    this.size = 44,
    this.iconSize = 22,
    this.backgroundColor,
    this.iconColor,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    final mw = context.mw;
    final fg = iconColor ?? mw.textPrimary;
    return MyWavePressable(
      onTap: onTap,
      borderRadius: BorderRadius.circular(size / 2),
      pressScale: 0.92,
      semanticLabel: semanticLabel,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: backgroundColor ?? Colors.transparent,
          shape: BoxShape.circle,
          border: borderColor != null ? Border.all(color: borderColor!) : null,
        ),
        child: Icon(
          icon,
          color: onTap == null ? fg.withValues(alpha: 0.4) : fg,
          size: iconSize,
        ),
      ),
    );
  }
}

/// Custom atmospheric spinner replacing Material CircularProgressIndicator.
class MyWaveLoader extends StatefulWidget {
  final double size;
  final Color? color;
  final double strokeWidth;

  const MyWaveLoader({
    super.key,
    this.size = 28,
    this.color,
    this.strokeWidth = 2.6,
  });

  @override
  State<MyWaveLoader> createState() => _MyWaveLoaderState();
}

class _MyWaveLoaderState extends State<MyWaveLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1150),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? context.mw.action;
    final reduce = MyWaveMotion.isReduced(context);
    return Semantics(
      label: 'Loading',
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (_, _) => CustomPaint(
            painter: _WaveArcPainter(
              progress: reduce ? 0.25 : _controller.value,
              color: color,
              strokeWidth: widget.strokeWidth,
            ),
          ),
        ),
      ),
    );
  }
}

class _WaveArcPainter extends CustomPainter {
  final double progress;
  final Color color;
  final double strokeWidth;

  _WaveArcPainter({
    required this.progress,
    required this.color,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.shortestSide - strokeWidth) / 2;

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = color.withValues(alpha: 0.18)
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth,
    );

    final start = progress * math.pi * 2 - math.pi / 2;
    const sweep = math.pi * 1.15;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      start,
      sweep,
      false,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = strokeWidth,
    );
  }

  @override
  bool shouldRepaint(covariant _WaveArcPainter old) =>
      old.progress != progress || old.color != color;
}

/// Fully custom gesture-driven slider replacing Material Slider/SliderTheme.
/// Features hover/drag expanding capsule thumb, smooth value tracking, and Semantics.
class MyWaveSlider extends StatefulWidget {
  final double value;
  final double min;
  final double max;
  final ValueChanged<double>? onChangeStart;
  final ValueChanged<double>? onChanged;
  final ValueChanged<double>? onChangeEnd;
  final Color? activeColor;
  final Color? inactiveColor;
  final Color? thumbColor;
  final double trackHeight;
  final String semanticLabel;

  const MyWaveSlider({
    super.key,
    required this.value,
    this.min = 0.0,
    this.max = 1.0,
    this.onChangeStart,
    this.onChanged,
    this.onChangeEnd,
    this.activeColor,
    this.inactiveColor,
    this.thumbColor,
    this.trackHeight = 4.0,
    this.semanticLabel = 'Slider',
  });

  @override
  State<MyWaveSlider> createState() => _MyWaveSliderState();
}

class _MyWaveSliderState extends State<MyWaveSlider> {
  bool _dragging = false;
  bool _hovered = false;
  double? _localValue;

  double get _range => math.max(0.0001, widget.max - widget.min);

  double _fractionFor(double v) => ((v - widget.min) / _range).clamp(0.0, 1.0);

  double _valueFromDx(double dx, double width) {
    final frac = (dx / math.max(1.0, width)).clamp(0.0, 1.0);
    return widget.min + frac * _range;
  }

  @override
  Widget build(BuildContext context) {
    final mw = context.mw;
    final active = widget.activeColor ?? mw.playerAccent;
    final inactive = widget.inactiveColor ?? Colors.white.withValues(alpha: 0.22);
    final thumb = widget.thumbColor ?? Colors.white;
    final current = (_dragging && _localValue != null)
        ? _localValue!
        : widget.value.clamp(widget.min, widget.max);
    final fraction = _fractionFor(current);
    final expanded = _dragging || _hovered;
    final thumbRadius = _dragging ? 7.0 : (_hovered ? 5.8 : 4.2);

    return Semantics(
      slider: true,
      label: widget.semanticLabel,
      value: '${(fraction * 100).round()}%',
      increasedValue: '${((fraction + 0.05).clamp(0.0, 1.0) * 100).round()}%',
      decreasedValue: '${((fraction - 0.05).clamp(0.0, 1.0) * 100).round()}%',
      onIncrease: widget.onChanged == null
          ? null
          : () {
              final next = (current + _range * 0.05).clamp(widget.min, widget.max);
              widget.onChanged?.call(next);
              widget.onChangeEnd?.call(next);
            },
      onDecrease: widget.onChanged == null
          ? null
          : () {
              final next = (current - _range * 0.05).clamp(widget.min, widget.max);
              widget.onChanged?.call(next);
              widget.onChangeEnd?.call(next);
            },
      child: MouseRegion(
        cursor: widget.onChanged != null
            ? SystemMouseCursors.click
            : SystemMouseCursors.basic,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: LayoutBuilder(
          builder: (ctx, box) {
            final width = box.maxWidth;
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragStart: widget.onChanged == null
                  ? null
                  : (d) {
                      final next = _valueFromDx(d.localPosition.dx, width);
                      setState(() {
                        _dragging = true;
                        _localValue = next;
                      });
                      widget.onChangeStart?.call(next);
                      widget.onChanged?.call(next);
                    },
              onHorizontalDragUpdate: widget.onChanged == null
                  ? null
                  : (d) {
                      final next = _valueFromDx(d.localPosition.dx, width);
                      setState(() => _localValue = next);
                      widget.onChanged?.call(next);
                    },
              onHorizontalDragEnd: widget.onChanged == null
                  ? null
                  : (_) {
                      final finalVal = _localValue ?? current;
                      setState(() {
                        _dragging = false;
                        _localValue = null;
                      });
                      widget.onChangeEnd?.call(finalVal);
                    },
              onHorizontalDragCancel: () {
                setState(() {
                  _dragging = false;
                  _localValue = null;
                });
              },
              onTapDown: widget.onChanged == null
                  ? null
                  : (d) {
                      final next = _valueFromDx(d.localPosition.dx, width);
                      widget.onChangeStart?.call(next);
                      widget.onChanged?.call(next);
                      widget.onChangeEnd?.call(next);
                    },
              child: SizedBox(
                height: 28,
                width: double.infinity,
                child: Center(
                  child: Stack(
                    clipBehavior: Clip.none,
                    alignment: Alignment.centerLeft,
                    children: [
                      AnimatedContainer(
                        duration: MyWaveMotion.press,
                        height: expanded ? widget.trackHeight + 1.4 : widget.trackHeight,
                        width: width,
                        decoration: BoxDecoration(
                          color: inactive,
                          borderRadius: MyWaveRadius.allPill,
                        ),
                      ),
                      AnimatedContainer(
                        duration: _dragging ? Duration.zero : MyWaveMotion.press,
                        height: expanded ? widget.trackHeight + 1.4 : widget.trackHeight,
                        width: (width * fraction).clamp(0.0, width),
                        decoration: BoxDecoration(
                          color: active,
                          borderRadius: MyWaveRadius.allPill,
                        ),
                      ),
                      Positioned(
                        left: ((width * fraction) - thumbRadius)
                            .clamp(0.0, math.max(0.0, width - thumbRadius * 2)),
                        child: AnimatedContainer(
                          duration: MyWaveMotion.press,
                          curve: MyWaveMotion.easeOutFluid,
                          width: thumbRadius * 2,
                          height: thumbRadius * 2,
                          decoration: BoxDecoration(
                            color: thumb,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.35),
                                blurRadius: expanded ? 8 : 4,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Custom atmospheric row primitive replacing Material ListTile.
class MyWaveTile extends StatelessWidget {
  final Widget? leading;
  final Widget title;
  final Widget? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool highlighted;
  final EdgeInsetsGeometry padding;

  const MyWaveTile({
    super.key,
    this.leading,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.highlighted = false,
    this.padding = const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
  });

  @override
  Widget build(BuildContext context) {
    final mw = context.mw;
    return MyWavePressable(
      onTap: onTap,
      borderRadius: MyWaveRadius.allMd,
      pressScale: 0.99,
      child: AnimatedContainer(
        duration: MyWaveMotion.resolve(context, MyWaveMotion.micro),
        padding: padding,
        decoration: BoxDecoration(
          color: highlighted
              ? (mw.isDark
                    ? Colors.white.withValues(alpha: 0.08)
                    : mw.highlight.withValues(alpha: 0.65))
              : Colors.transparent,
          borderRadius: MyWaveRadius.allMd,
        ),
        child: Row(
          children: [
            if (leading != null) ...[
              leading!,
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  title,
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    subtitle!,
                  ],
                ],
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: 8),
              trailing!,
            ],
          ],
        ),
      ),
    );
  }
}

/// Shimmering atmospheric skeleton placeholder for async content loading.
class MyWaveSkeleton extends StatefulWidget {
  final double width;
  final double height;
  final BorderRadius? borderRadius;

  const MyWaveSkeleton({
    super.key,
    required this.width,
    required this.height,
    this.borderRadius,
  });

  @override
  State<MyWaveSkeleton> createState() => _MyWaveSkeletonState();
}

class _MyWaveSkeletonState extends State<MyWaveSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mw = context.mw;
    final reduce = MyWaveMotion.isReduced(context);
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, _) {
        final alpha = reduce ? 0.09 : (0.06 + 0.07 * _ctrl.value);
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            color: (mw.isDark ? Colors.white : Colors.black).withValues(
              alpha: alpha,
            ),
            borderRadius: widget.borderRadius ?? MyWaveRadius.allSm,
          ),
        );
      },
    );
  }
}

/// Custom non-Material toast overlay replacing ScaffoldMessenger SnackBars.
class MyWaveToast {
  static OverlayEntry? _activeEntry;
  static Timer? _activeTimer;

  static void show(
    BuildContext context,
    String message, {
    IconData? icon,
    bool isError = false,
    Duration duration = const Duration(seconds: 3),
  }) {
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;

    _activeTimer?.cancel();
    _activeEntry?.remove();

    final mw = context.mw;
    final entry = OverlayEntry(
      builder: (ctx) => Positioned(
        left: 20,
        right: 20,
        bottom: MediaQuery.paddingOf(ctx).bottom + 92,
        child: IgnorePointer(
          child: Center(
            child: ClipRRect(
              borderRadius: MyWaveRadius.allLg,
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                child: Container(
                  constraints: const BoxConstraints(maxWidth: 420),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: (isError ? mw.danger : mw.surface).withValues(
                      alpha: 0.94,
                    ),
                    borderRadius: MyWaveRadius.allLg,
                    border: Border.all(
                      color: isError
                          ? mw.danger.withValues(alpha: 0.5)
                          : mw.glassBorder,
                    ),
                    boxShadow: MyWaveElevation.soft(mw.isDark),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (icon != null) ...[
                        Icon(
                          icon,
                          size: 18,
                          color: isError
                              ? (mw.isDark ? const Color(0xFF1F070A) : Colors.white)
                              : mw.action,
                        ),
                        const SizedBox(width: 10),
                      ],
                      Flexible(
                        child: Text(
                          message,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: isError
                                ? (mw.isDark
                                      ? const Color(0xFF1F070A)
                                      : Colors.white)
                                : mw.textPrimary,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            decoration: TextDecoration.none,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    _activeEntry = entry;
    overlay.insert(entry);
    _activeTimer = Timer(duration, () {
      entry.remove();
      if (_activeEntry == entry) {
        _activeEntry = null;
      }
    });
  }
}

/// Official Telegram paper-plane glyph vector painter for "Continue with Telegram" button.
class TelegramLogoIcon extends StatelessWidget {
  final double size;
  final Color color;

  const TelegramLogoIcon({
    super.key,
    this.size = 20,
    this.color = Colors.white,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _TelegramPlanePainter(color)),
    );
  }
}

class _TelegramPlanePainter extends CustomPainter {
  final Color color;
  const _TelegramPlanePainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final path = Path()
      ..moveTo(w * 0.94, h * 0.14)
      ..lineTo(w * 0.08, h * 0.48)
      ..cubicTo(w * 0.02, h * 0.50, w * 0.02, h * 0.56, w * 0.08, h * 0.58)
      ..lineTo(w * 0.30, h * 0.65)
      ..lineTo(w * 0.80, h * 0.32)
      ..cubicTo(w * 0.83, h * 0.30, w * 0.85, h * 0.32, w * 0.82, h * 0.35)
      ..lineTo(w * 0.42, h * 0.72)
      ..lineTo(w * 0.40, h * 0.91)
      ..cubicTo(w * 0.42, h * 0.91, w * 0.44, h * 0.90, w * 0.46, h * 0.88)
      ..lineTo(w * 0.56, h * 0.78)
      ..lineTo(w * 0.77, h * 0.94)
      ..cubicTo(w * 0.82, h * 0.97, w * 0.86, h * 0.95, w * 0.87, h * 0.89)
      ..lineTo(w * 0.99, h * 0.21)
      ..cubicTo(w * 1.00, h * 0.15, w * 0.97, h * 0.12, w * 0.94, h * 0.14)
      ..close();

    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _TelegramPlanePainter old) => old.color != color;
}
