import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../logic/stats.dart';
import '../../theme/app_theme.dart';

/// Kalender-Heatmap der letzten Wochen (Spalten = Wochen, Zeilen = Mo–So).
class Heatmap extends StatelessWidget {
  const Heatmap({super.key, required this.stats, required this.today, required this.onTapDay, this.weeks = 18});

  final Stats stats;
  final DateTime today;
  final int weeks;
  final void Function(DateTime day) onTapDay;

  @override
  Widget build(BuildContext context) {
    final cs = context.cs;
    final lastMonday = startOfWeek(today);
    final firstMonday = addDays(lastMonday, -7 * (weeks - 1));
    final days = stats.range(firstMonday, addDays(lastMonday, 6));
    final todayStart = startOfDay(today);

    return LayoutBuilder(
      builder: (context, c) {
        const labelW = 22.0;
        const gap = 4.0;
        final cell = ((c.maxWidth - labelW - gap * (weeks - 1)) / weeks).clamp(8.0, 22.0);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Monatsbeschriftung
            SizedBox(
              height: 18,
              child: Stack(
                children: [
                  for (var w = 0; w < weeks; w++)
                    if (w == 0 || addDays(firstMonday, 7 * w).month != addDays(firstMonday, 7 * (w - 1)).month)
                      Positioned(
                        left: labelW + w * (cell + gap),
                        child: Text(
                          monthShort[addDays(firstMonday, 7 * w).month - 1],
                          style: context.tt.labelSmall?.copyWith(color: cs.onSurfaceVariant),
                        ),
                      ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: labelW,
                  child: Column(
                    children: [
                      for (var d = 0; d < 7; d++)
                        SizedBox(
                          height: cell + gap,
                          child: d.isEven
                              ? Text(
                                  weekdayShort[d],
                                  style: context.tt.labelSmall?.copyWith(color: cs.onSurfaceVariant, fontSize: 9),
                                )
                              : null,
                        ),
                    ],
                  ),
                ),
                for (var w = 0; w < weeks; w++)
                  Padding(
                    padding: EdgeInsets.only(right: w == weeks - 1 ? 0 : gap),
                    child: Column(
                      children: [
                        for (var d = 0; d < 7; d++)
                          Padding(
                            padding: const EdgeInsets.only(bottom: gap),
                            child: _Cell(
                              stat: days[w * 7 + d],
                              size: cell,
                              isToday: days[w * 7 + d].day == todayStart,
                              isFuture: days[w * 7 + d].day.isAfter(todayStart),
                              delay: Duration(milliseconds: 8 * (w * 7 + d)),
                              onTap: () => onTapDay(days[w * 7 + d].day),
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Text('weniger', style: context.tt.labelSmall?.copyWith(color: cs.onSurfaceVariant)),
                const SizedBox(width: 6),
                for (final p in [0.0, 0.3, 0.6, 0.9, 1.0])
                  Padding(
                    padding: const EdgeInsets.only(right: 3),
                    child: Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(color: heatColor(context, p), borderRadius: BorderRadius.circular(3)),
                    ),
                  ),
                const SizedBox(width: 3),
                Text('Ziel', style: context.tt.labelSmall?.copyWith(color: cs.onSurfaceVariant)),
              ],
            ),
          ],
        );
      },
    );
  }
}

Color heatColor(BuildContext context, double progress) {
  final cs = context.cs;
  final empty = cs.primary.withValues(alpha: context.isDark ? 0.08 : 0.07);
  if (progress <= 0) return empty;
  if (progress >= 1) return context.tl.waterBottom;
  return Color.lerp(context.tl.waterTop.withValues(alpha: 0.25), context.tl.waterTop, progress)!;
}

class _Cell extends StatelessWidget {
  const _Cell({
    required this.stat,
    required this.size,
    required this.isToday,
    required this.isFuture,
    required this.delay,
    required this.onTap,
  });

  final DayStat stat;
  final double size;
  final bool isToday;
  final bool isFuture;
  final Duration delay;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: isFuture ? null : onTap,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 400) + delay,
        curve: Interval(delay.inMilliseconds / (400 + delay.inMilliseconds), 1, curve: Curves.easeOutBack),
        builder: (_, v, child) => Transform.scale(scale: v, child: child),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: isFuture ? Colors.transparent : heatColor(context, stat.progress),
            borderRadius: BorderRadius.circular(size * 0.28),
            border: isToday ? Border.all(color: context.cs.primary, width: 2) : null,
          ),
        ),
      ),
    );
  }
}
