import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/format.dart';
import '../state/providers.dart';
import '../theme/app_theme.dart';

void haptic(WidgetRef ref, {bool strong = false}) {
  if (!ref.read(settingsProvider).haptics) return;
  strong ? HapticFeedback.mediumImpact() : HapticFeedback.lightImpact();
}

/// Abgerundete Karte im App-Stil.
class AppCard extends StatelessWidget {
  const AppCard({super.key, required this.child, this.padding = const EdgeInsets.all(20), this.onTap, this.gradient});

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Gradient? gradient;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(28);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: gradient == null ? context.tl.card : null,
        gradient: gradient,
        borderRadius: radius,
        border: context.isDark ? Border.all(color: Colors.white.withValues(alpha: 0.05)) : null,
        boxShadow: context.isDark
            ? null
            : [
                BoxShadow(
                  color: context.cs.primary.withValues(alpha: 0.07),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
      ),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

/// Skaliert beim Drücken leicht – für ein „taktiles" Gefühl.
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.child, this.onTap, this.onLongPress, this.scale = 0.94});

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double scale;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _set(true),
      onTapUp: (_) => _set(false),
      onTapCancel: () => _set(false),
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      child: AnimatedScale(
        scale: _down ? widget.scale : 1,
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutBack,
        child: widget.child,
      ),
    );
  }
}

/// Zahl, die animiert hoch- bzw. runterzählt.
class AnimatedMl extends StatelessWidget {
  const AnimatedMl(this.value, {super.key, this.style, this.format, this.duration = const Duration(milliseconds: 900)});

  final num value;
  final TextStyle? style;
  final String Function(num v)? format;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: value.toDouble()),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (_, v, _) => Text((format ?? formatInt)(v), style: style),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key, this.trailing, this.padding = const EdgeInsets.fromLTRB(4, 24, 4, 12)});

  final String title;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Row(
        children: [
          Expanded(child: Text(title, style: context.tt.titleMedium)),
          ?trailing,
        ],
      ),
    );
  }
}

/// Runder, farbig hinterlegter Icon-Container.
class IconBubble extends StatelessWidget {
  const IconBubble(this.icon, {super.key, this.color, this.size = 44, this.filled = false});

  final IconData icon;
  final Color? color;
  final double size;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final c = color ?? context.cs.primary;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: filled
            ? LinearGradient(
                colors: [Color.alphaBlend(Colors.white.withValues(alpha: 0.25), c), c],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              )
            : null,
        color: filled ? null : c.withValues(alpha: context.isDark ? 0.18 : 0.12),
        borderRadius: BorderRadius.circular(size * 0.36),
      ),
      child: Icon(icon, color: filled ? Colors.white : c, size: size * 0.52),
    );
  }
}

/// Weicher, farbiger Hintergrund mit Lichtflecken.
class AmbientBackground extends StatelessWidget {
  const AmbientBackground({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = context.cs.primary;
    return Stack(
      children: [
        Positioned.fill(child: ColoredBox(color: context.tl.background)),
        Positioned(
          top: -140,
          right: -120,
          child: _Glow(color: p.withValues(alpha: context.isDark ? 0.20 : 0.14), size: 380),
        ),
        Positioned(
          top: 260,
          left: -160,
          child: _Glow(color: context.tl.waterTop.withValues(alpha: context.isDark ? 0.10 : 0.12), size: 340),
        ),
        Positioned.fill(child: child),
      ],
    );
  }
}

class _Glow extends StatelessWidget {
  const _Glow({required this.color, required this.size});
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: [color, color.withValues(alpha: 0)]),
        ),
      ),
    );
  }
}

void showAppSnack(BuildContext context, String text, {String? actionLabel, VoidCallback? onAction, IconData? icon}) {
  final m = ScaffoldMessenger.of(context);
  m.hideCurrentSnackBar();
  m.showSnackBar(
    SnackBar(
      content: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, size: 20, color: Theme.of(context).snackBarTheme.contentTextStyle?.color),
            const SizedBox(width: 12),
          ],
          Expanded(child: Text(text)),
        ],
      ),
      action: actionLabel == null ? null : SnackBarAction(label: actionLabel, onPressed: onAction ?? () {}),
      duration: const Duration(seconds: 4),
    ),
  );
}
