import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// Kreisförmige „Wasserkugel" mit animierten Wellen, aufsteigenden Bläschen
/// und Fortschrittsring. Der Inhalt wird zweimal gezeichnet: normal und – vom
/// Wasser abgeschnitten – in Weiß, sodass Text im Wasser lesbar bleibt.
class WaterOrb extends StatefulWidget {
  const WaterOrb({
    super.key,
    required this.progress,
    required this.size,
    required this.contentBuilder,
    this.splash = 0,
  });

  final double progress;
  final double size;

  /// Erhält die Textfarbe (normal bzw. im Wasser).
  final Widget Function(BuildContext context, Color color, bool inWater) contentBuilder;

  /// Bei jeder Änderung schwappt das Wasser.
  final int splash;

  @override
  State<WaterOrb> createState() => _WaterOrbState();
}

class _WaterOrbState extends State<WaterOrb> with TickerProviderStateMixin {
  // Eine Periode = 12 s. Alle Bewegungen laufen eine ganze Zahl von Zyklen pro
  // Periode, damit die Animation nahtlos in sich übergeht.
  late final AnimationController _wave = AnimationController(vsync: this, duration: const Duration(seconds: 12))
    ..repeat();
  late final AnimationController _slosh = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
    value: 1,
  );
  late final AnimationController _level = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );
  late Animation<double> _levelAnim = AlwaysStoppedAnimation(_visual(widget.progress));

  /// Fortschritt des Rings – nicht begrenzt, damit er über 100 % weiterlaufen kann.
  late Animation<double> _ringAnim = AlwaysStoppedAnimation(math.max(0, widget.progress));

  double _visual(double p) {
    if (p <= 0) return 0;
    return 0.04 + 0.96 * p.clamp(0.0, 1.0);
  }

  @override
  void initState() {
    super.initState();
    _animateTo(widget.progress, from: 0);
  }

  void _animateTo(double progress, {double? from}) {
    final begin = from ?? _levelAnim.value;
    final ringBegin = from ?? _ringAnim.value;
    final curve = CurvedAnimation(parent: _level, curve: Curves.easeOutCubic);
    _levelAnim = Tween(begin: begin, end: _visual(progress)).animate(curve);
    _ringAnim = Tween(begin: ringBegin, end: math.max(0.0, progress)).animate(curve);
    _level.forward(from: 0);
  }

  @override
  void didUpdateWidget(WaterOrb old) {
    super.didUpdateWidget(old);
    if (old.progress != widget.progress) _animateTo(widget.progress);
    if (old.splash != widget.splash) _slosh.forward(from: 0);
  }

  @override
  void dispose() {
    _wave.dispose();
    _slosh.dispose();
    _level.dispose();
    super.dispose();
  }

  double get _amplitude {
    final v = _slosh.value;
    final base = widget.size * 0.018;
    if (v >= 1) return base;
    return base * (1 + 3.2 * (1 - v) * (0.6 + 0.4 * math.cos(v * math.pi * 6)).abs());
  }

  @override
  Widget build(BuildContext context) {
    final tl = context.tl;
    final cs = context.cs;
    final ringWidth = widget.size * 0.035;
    return RepaintBoundary(
      child: SizedBox.square(
        dimension: widget.size,
        child: AnimatedBuilder(
          animation: Listenable.merge([_wave, _slosh, _level]),
          builder: (context, _) {
            final level = _levelAnim.value;
            final phase = _wave.value * 2 * math.pi * 2; // 2 Wellenzyklen pro Periode
            final amp = _amplitude;
            final inner = widget.size - ringWidth * 4;
            return Stack(
              alignment: Alignment.center,
              children: [
                CustomPaint(
                  size: Size.square(widget.size),
                  painter: _RingPainter(
                    progress: _ringAnim.value,
                    width: ringWidth,
                    track: cs.primary.withValues(alpha: context.isDark ? 0.14 : 0.10),
                    laps: [
                      (tl.waterTop, tl.waterBottom),
                      (const Color(0xFF6EE7C8), tl.success),
                      (const Color(0xFFFFC56E), tl.warmth),
                      (const Color(0xFFF9A8D4), const Color(0xFFEC4899)),
                      (const Color(0xFFC4B5FD), const Color(0xFF8B5CF6)),
                    ],
                  ),
                ),
                SizedBox.square(
                  dimension: inner,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: tl.card,
                      boxShadow: [
                        BoxShadow(
                          color: tl.waterBottom.withValues(alpha: context.isDark ? 0.25 : 0.18),
                          blurRadius: 40,
                          spreadRadius: 2,
                          offset: const Offset(0, 16),
                        ),
                      ],
                    ),
                    child: ClipOval(
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          CustomPaint(
                            painter: _WaterPainter(
                              level: level,
                              phase: phase,
                              amplitude: amp,
                              top: tl.waterTop,
                              bottom: tl.waterBottom,
                              time: _wave.value,
                            ),
                          ),
                          Center(child: widget.contentBuilder(context, cs.onSurface, false)),
                          ClipPath(
                            clipper: _WaveClipper(level: level, phase: phase, amplitude: amp),
                            child: Center(child: widget.contentBuilder(context, Colors.white, true)),
                          ),
                          // Glanzlicht
                          IgnorePointer(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: RadialGradient(
                                  center: const Alignment(-0.45, -0.55),
                                  radius: 0.9,
                                  colors: [
                                    Colors.white.withValues(alpha: context.isDark ? 0.06 : 0.22),
                                    Colors.transparent,
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

Path _wavePath(Size size, double level, double phase, double amplitude, {double freq = 1.6, double shift = 0}) {
  final y0 = size.height * (1 - level);
  final path = Path()..moveTo(0, size.height);
  const steps = 48;
  for (var i = 0; i <= steps; i++) {
    final x = size.width * i / steps;
    final y = y0 + amplitude * math.sin((x / size.width) * 2 * math.pi * freq + phase + shift);
    path.lineTo(x, y);
  }
  path
    ..lineTo(size.width, size.height)
    ..close();
  return path;
}

class _WaveClipper extends CustomClipper<Path> {
  _WaveClipper({required this.level, required this.phase, required this.amplitude});
  final double level, phase, amplitude;

  @override
  Path getClip(Size size) => level <= 0 ? Path() : _wavePath(size, level, phase, amplitude);

  @override
  bool shouldReclip(_WaveClipper old) => old.level != level || old.phase != phase || old.amplitude != amplitude;
}

class _WaterPainter extends CustomPainter {
  _WaterPainter({
    required this.level,
    required this.phase,
    required this.amplitude,
    required this.top,
    required this.bottom,
    required this.time,
  });

  final double level, phase, amplitude, time;
  final Color top, bottom;

  static final _bubbles = List.generate(14, (i) {
    final r = math.Random(i * 7919);
    return (
      x: r.nextDouble(),
      offset: r.nextDouble(),
      // ganze Anzahl Aufstiege pro Periode → nahtloser Loop
      rises: 2 + r.nextInt(4),
      radius: 2.0 + r.nextDouble() * 4.5,
    );
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (level <= 0) return;
    final rect = Offset.zero & size;
    final waterTop = size.height * (1 - level);

    // hintere Welle (heller, gegenläufig)
    // -1.5 × phase = -3 ganze Zyklen pro Periode → nahtlos
    final back = _wavePath(size, level, -phase * 1.5, amplitude * 1.1, freq: 1.2, shift: math.pi / 2);
    canvas.drawPath(back, Paint()..color = top.withValues(alpha: 0.45));

    // vordere Welle mit Verlauf
    final front = _wavePath(size, level, phase, amplitude);
    canvas.drawPath(
      front,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [top, bottom],
        ).createShader(Rect.fromLTRB(0, waterTop - amplitude, size.width, size.height)),
    );

    // Bläschen
    canvas.save();
    canvas.clipPath(front);
    final bubblePaint = Paint()..color = Colors.white.withValues(alpha: 0.28);
    final waterHeight = size.height - waterTop;
    for (final b in _bubbles) {
      final t = (time * b.rises + b.offset) % 1.0;
      final y = size.height - t * (waterHeight + 20);
      final x = size.width * b.x + math.sin((t * 4 + b.offset) * math.pi) * 6;
      final fade = (1 - t).clamp(0.0, 1.0);
      bubblePaint.color = Colors.white.withValues(alpha: 0.32 * fade);
      canvas.drawCircle(Offset(x, y), b.radius * (0.6 + 0.4 * fade), bubblePaint);
    }
    canvas.restore();

    // feine Lichtkante an der Oberfläche
    final edge = Path();
    const steps = 48;
    for (var i = 0; i <= steps; i++) {
      final x = size.width * i / steps;
      final y = waterTop + amplitude * math.sin((x / size.width) * 2 * math.pi * 1.6 + phase);
      i == 0 ? edge.moveTo(x, y) : edge.lineTo(x, y);
    }
    canvas.drawPath(
      edge,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Colors.white.withValues(alpha: 0.35),
    );
    canvas.clipRect(rect);
  }

  @override
  bool shouldRepaint(_WaterPainter old) => true;
}

/// Fortschrittsring. Über 100 % beginnt eine neue Runde in der nächsten Farbe;
/// die abgeschlossene Runde bleibt darunter sichtbar.
class _RingPainter extends CustomPainter {
  _RingPainter({required this.progress, required this.width, required this.track, required this.laps});
  final double progress, width;
  final Color track;
  final List<(Color, Color)> laps;

  static const _start = -math.pi / 2;

  (Color, Color) _lap(int i) => laps[i % laps.length];

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width / 2 - width / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..color = track,
    );
    if (progress <= 0) return;

    var lap = progress.floor();
    var rem = progress - lap;
    // Genau auf einer Rundengrenze: die abgeschlossene Runde voll zeigen.
    if (rem < 0.0005) {
      lap -= 1;
      rem = 1;
    }

    if (lap >= 1) {
      // vorherige Runde komplett
      final (a, b) = _lap(lap - 1);
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..shader = SweepGradient(colors: [a, b, a], transform: const GradientRotation(_start)).createShader(rect),
      );
    }

    final (a, b) = _lap(lap);
    final sweep = 2 * math.pi * rem;
    final end = Offset(center.dx + radius * math.cos(_start + sweep), center.dy + radius * math.sin(_start + sweep));

    // Schatten an der Spitze, damit die neue Runde sichtbar über der alten liegt
    if (lap >= 1) {
      canvas.drawCircle(
        end,
        width * 0.7,
        Paint()
          ..color = Colors.black.withValues(alpha: 0.35)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, width * 0.5),
      );
    }

    canvas.drawArc(
      rect,
      _start,
      sweep,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        // gerader Anfang – sonst sitzt oben ein Halbkreis auf der alten Runde
        ..strokeCap = StrokeCap.butt
        ..shader = SweepGradient(
          // ab der 2. Runde weich aus der Farbe der alten Runde einblenden
          colors: lap >= 1 ? [_lap(lap - 1).$1, a, b] : [a, b],
          stops: lap >= 1
              ? [0, math.min(0.12, rem * 0.45).clamp(0.0005, 1.0), rem.clamp(0.001, 1.0)]
              : [0, rem.clamp(0.001, 1.0)],
          transform: const GradientRotation(_start),
        ).createShader(rect),
    );
    canvas.drawCircle(end, width / 2, Paint()..color = b);

    // Leuchtpunkt am Ende
    canvas.drawCircle(end, width * 0.9, Paint()..color = b.withValues(alpha: 0.25));
    canvas.drawCircle(end, width * 0.38, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.progress != progress || old.track != track || old.laps != laps;
}
