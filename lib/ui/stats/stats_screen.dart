import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format.dart';
import '../../logic/stats.dart';
import '../../state/providers.dart';
import '../../theme/app_theme.dart';
import '../common.dart';
import 'day_sheet.dart';
import 'heatmap.dart';

enum _Period { week, month, year }

class StatsScreen extends ConsumerStatefulWidget {
  const StatsScreen({super.key});

  @override
  ConsumerState<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends ConsumerState<StatsScreen> {
  _Period _period = _Period.week;
  int _offset = 0; // 0 = aktueller Zeitraum, -1 = vorheriger …

  (DateTime, DateTime) _range(DateTime today) {
    switch (_period) {
      case _Period.week:
        final start = addDays(startOfWeek(today), 7 * _offset);
        return (start, addDays(start, 6));
      case _Period.month:
        final start = DateTime(today.year, today.month + _offset, 1);
        return (start, DateTime(start.year, start.month + 1, 0));
      case _Period.year:
        final start = DateTime(today.year + _offset, 1, 1);
        return (start, DateTime(start.year, 12, 31));
    }
  }

  String _label(DateTime from, DateTime to) {
    switch (_period) {
      case _Period.week:
        if (_offset == 0) return 'Diese Woche';
        if (_offset == -1) return 'Letzte Woche';
        return '${from.day}.${from.month}. – ${to.day}.${to.month}.${to.year}';
      case _Period.month:
        const months = [
          'Januar',
          'Februar',
          'März',
          'April',
          'Mai',
          'Juni',
          'Juli',
          'August',
          'September',
          'Oktober',
          'November',
          'Dezember',
        ];
        return '${months[from.month - 1]} ${from.year}';
      case _Period.year:
        return '${from.year}';
    }
  }

  @override
  Widget build(BuildContext context) {
    final stats = ref.watch(statsProvider);
    final streak = ref.watch(streakProvider);
    final today = ref.watch(currentDayProvider);
    final (from, to) = _range(today);
    final summary = stats.summarize(from, to);
    final hasData = ref.watch(waterDataProvider.select((d) => d.entries.isNotEmpty));
    final cs = context.cs;

    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        SliverSafeArea(
          bottom: false,
          sliver: SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            sliver: SliverToBoxAdapter(
              child: Text('Statistik', style: context.tt.headlineMedium).animate().fadeIn().slideY(begin: -0.2),
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 120),
          sliver: SliverList.list(
            children: [
              SegmentedButton<_Period>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: _Period.week, label: Text('Woche')),
                  ButtonSegment(value: _Period.month, label: Text('Monat')),
                  ButtonSegment(value: _Period.year, label: Text('Jahr')),
                ],
                selected: {_period},
                onSelectionChanged: (s) => setState(() {
                  _period = s.first;
                  _offset = 0;
                }),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  IconButton.filledTonal(
                    onPressed: () => setState(() => _offset--),
                    icon: const Icon(Icons.chevron_left_rounded),
                  ),
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: 250.ms,
                      child: Text(
                        _label(from, to),
                        key: ValueKey('$_period$_offset'),
                        textAlign: TextAlign.center,
                        style: context.tt.titleMedium,
                      ),
                    ),
                  ),
                  IconButton.filledTonal(
                    onPressed: _offset >= 0 ? null : () => setState(() => _offset++),
                    icon: const Icon(Icons.chevron_right_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _ChartCard(
                key: ValueKey('chart$_period$_offset'),
                period: _period,
                stats: stats,
                summary: summary,
                from: from,
                to: to,
                today: today,
              ),
              const SizedBox(height: 14),
              _SummaryGrid(summary: summary, streak: streak),
              SectionTitle(
                'Tage bearbeiten',
                trailing: Text(
                  'antippen zum Ändern',
                  style: context.tt.labelMedium?.copyWith(color: cs.onSurfaceVariant),
                ),
              ),
              _DayList(
                days: summary.days
                    .where((d) => !d.day.isAfter(today))
                    .toList()
                    .reversed
                    .take(_period == _Period.year ? 14 : 31)
                    .toList(),
                today: today,
              ).animate().fadeIn(delay: 120.ms),
              SectionTitle(
                'Kalender',
                trailing: Text('letzte 18 Wochen', style: context.tt.labelMedium?.copyWith(color: cs.onSurfaceVariant)),
              ),
              AppCard(
                child: Heatmap(stats: stats, today: today, onTapDay: (d) => showDaySheet(context, d)),
              ).animate().fadeIn(delay: 150.ms),
              const SectionTitle('Wann trinkst du?'),
              _HourlyCard(values: stats.hourlyAverage(from, to), hasData: hasData).animate().fadeIn(delay: 200.ms),
              const SectionTitle('Wochentage'),
              _WeekdayCard(values: stats.weekdayAverage()).animate().fadeIn(delay: 250.ms),
            ],
          ),
        ),
      ],
    );
  }
}

class _ChartCard extends StatelessWidget {
  const _ChartCard({
    super.key,
    required this.period,
    required this.stats,
    required this.summary,
    required this.from,
    required this.to,
    required this.today,
  });

  final _Period period;
  final Stats stats;
  final PeriodSummary summary;
  final DateTime from, to, today;

  @override
  Widget build(BuildContext context) {
    final cs = context.cs;
    final tl = context.tl;

    // Werte je Balken
    final values = <double>[];
    final goals = <double>[];
    final labels = <String>[];
    final days = <DateTime?>[];
    if (period == _Period.year) {
      for (var m = 0; m < 12; m++) {
        final s = DateTime(from.year, m + 1, 1);
        final e = DateTime(from.year, m + 2, 0);
        final sum = stats.summarize(s, e);
        values.add(sum.average.toDouble());
        goals.add(sum.days.isEmpty ? 0 : sum.days.map((d) => d.goal).reduce((a, b) => a + b) / sum.days.length);
        labels.add(monthShort[m].substring(0, 1));
        days.add(null);
      }
    } else {
      for (final d in summary.days) {
        values.add(d.total.toDouble());
        goals.add(d.goal.toDouble());
        labels.add(period == _Period.week ? weekdayShort[d.day.weekday - 1] : '${d.day.day}');
        days.add(d.day);
      }
    }
    // Ziellinie = Grundziel (ohne Sport-/Hitze-Zuschlag) am letzten Tag des
    // Zeitraums bis heute. Früher war's das Maximum aller Tagesziele – ein
    // einziger Sporttag hat die Linie für die ganze Woche/den Monat angehoben.
    // Ob ein Tag sein (ggf. erhöhtes) Ziel geschafft hat, zeigt die Balkenfarbe.
    final refDay = to.isAfter(today) ? today : to;
    final goalLine = refDay.isBefore(from) ? 0.0 : stats.data.baseGoalOn(dayKey(refDay), stats.currentGoal).toDouble();
    final maxY = math.max(goalLine, values.fold(0.0, math.max)) * 1.15 + 1;
    final barWidth = switch (period) {
      _Period.week => 22.0,
      _Period.month => 6.0,
      _Period.year => 14.0,
    };

    return AppCard(
      padding: const EdgeInsets.fromLTRB(20, 20, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Ø pro Tag', style: context.tt.labelLarge?.copyWith(color: cs.onSurfaceVariant)),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              AnimatedMl(
                summary.average,
                format: (v) => formatMl(v.round()),
                style: context.tt.headlineLarge?.copyWith(color: cs.primary),
              ),
              const SizedBox(width: 10),
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  '· ${formatLiters(summary.total)} gesamt',
                  style: context.tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 210,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 900),
              curve: Curves.easeOutCubic,
              builder: (context, t, _) => BarChart(
                BarChartData(
                  maxY: maxY,
                  minY: 0,
                  alignment: BarChartAlignment.spaceAround,
                  gridData: const FlGridData(show: false),
                  borderData: FlBorderData(show: false),
                  extraLinesData: ExtraLinesData(
                    horizontalLines: [
                      if (goalLine > 0)
                        HorizontalLine(
                          y: goalLine,
                          color: tl.success.withValues(alpha: 0.8),
                          strokeWidth: 1.5,
                          dashArray: [6, 5],
                          label: HorizontalLineLabel(
                            show: true,
                            alignment: Alignment.topRight,
                            style: context.tt.labelSmall?.copyWith(color: tl.success, fontWeight: FontWeight.w800),
                            labelResolver: (_) => 'Ziel',
                          ),
                        ),
                    ],
                  ),
                  titlesData: FlTitlesData(
                    leftTitles: const AxisTitles(),
                    rightTitles: const AxisTitles(),
                    topTitles: const AxisTitles(),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 26,
                        getTitlesWidget: (value, meta) {
                          final i = value.toInt();
                          if (i < 0 || i >= labels.length) return const SizedBox.shrink();
                          if (period == _Period.month && i % 5 != 0 && i != labels.length - 1) {
                            return const SizedBox.shrink();
                          }
                          final isToday = days[i] != null && days[i] == startOfDay(today);
                          return SideTitleWidget(
                            meta: meta,
                            child: Text(
                              labels[i],
                              style: context.tt.labelSmall?.copyWith(
                                color: isToday ? cs.primary : cs.onSurfaceVariant,
                                fontWeight: isToday ? FontWeight.w800 : FontWeight.w600,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  barTouchData: BarTouchData(
                    touchTooltipData: BarTouchTooltipData(
                      getTooltipColor: (_) => context.isDark ? const Color(0xFFE8EEFA) : const Color(0xFF0E1A31),
                      tooltipBorderRadius: BorderRadius.circular(12),
                      getTooltipItem: (group, gi, rod, ri) => BarTooltipItem(
                        formatMl(values[group.x]),
                        TextStyle(
                          fontFamily: 'Manrope',
                          fontWeight: FontWeight.w800,
                          color: context.isDark ? const Color(0xFF0E1A31) : Colors.white,
                        ),
                      ),
                    ),
                    touchCallback: (event, response) {
                      if (event is FlTapUpEvent && response?.spot != null) {
                        final day = days[response!.spot!.touchedBarGroupIndex];
                        if (day != null && !day.isAfter(today)) showDaySheet(context, day);
                      }
                    },
                  ),
                  barGroups: [
                    for (var i = 0; i < values.length; i++)
                      BarChartGroupData(
                        x: i,
                        barRods: [
                          BarChartRodData(
                            toY: values[i] * t,
                            width: barWidth,
                            borderRadius: BorderRadius.circular(barWidth / 2.2),
                            gradient: LinearGradient(
                              begin: Alignment.bottomCenter,
                              end: Alignment.topCenter,
                              colors: goals[i] > 0 && values[i] >= goals[i]
                                  ? [tl.waterBottom, tl.waterTop]
                                  : [tl.waterBottom.withValues(alpha: 0.45), tl.waterTop.withValues(alpha: 0.45)],
                            ),
                            backDrawRodData: BackgroundBarChartRodData(
                              show: true,
                              toY: maxY,
                              color: cs.primary.withValues(alpha: context.isDark ? 0.06 : 0.05),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    ).animate().fadeIn(duration: 350.ms).slideY(begin: 0.05);
  }
}

class _SummaryGrid extends StatelessWidget {
  const _SummaryGrid({required this.summary, required this.streak});
  final PeriodSummary summary;
  final StreakInfo streak;

  @override
  Widget build(BuildContext context) {
    final tl = context.tl;
    final best = summary.best;
    final tiles = [
      _Tile(
        icon: Icons.flag_rounded,
        color: tl.success,
        title: 'Ziel erreicht',
        value: '${summary.reachedDays}/${summary.countedDays}',
        sub: '${(summary.successRate * 100).round()} % der Tage',
      ),
      _Tile(
        icon: Icons.local_fire_department_rounded,
        color: tl.warmth,
        title: 'Serie',
        value: '${streak.current} ${streak.current == 1 ? 'Tag' : 'Tage'}',
        sub: 'Rekord: ${streak.longest}',
      ),
      _Tile(
        icon: Icons.emoji_events_rounded,
        color: const Color(0xFFF5B400),
        title: 'Bester Tag',
        value: best == null ? '–' : formatMl(best.total),
        sub: best == null
            ? 'noch keine Daten'
            : '${weekdayShort[best.day.weekday - 1]}, ${best.day.day}.${best.day.month}.',
      ),
      _Tile(
        icon: Icons.water_rounded,
        color: context.cs.primary,
        title: 'Gesamt',
        value: formatLiters(summary.total),
        sub: '≈ ${(summary.total / 250).round()} Gläser',
      ),
    ];
    return LayoutBuilder(
      builder: (context, c) {
        final w = (c.maxWidth - 12) / 2;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final (i, t) in tiles.indexed)
              SizedBox(
                width: w,
                child: t,
              ).animate().fadeIn(delay: (60 * i).ms).scale(begin: const Offset(0.92, 0.92), curve: Curves.easeOutBack),
          ],
        );
      },
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.icon, required this.color, required this.title, required this.value, required this.sub});
  final IconData icon;
  final Color color;
  final String title, value, sub;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconBubble(icon, color: color, size: 38),
          const SizedBox(height: 12),
          Text(title, style: context.tt.labelMedium?.copyWith(color: context.cs.onSurfaceVariant)),
          Text(value, style: context.tt.titleLarge, maxLines: 1, overflow: TextOverflow.ellipsis),
          Text(
            sub,
            style: context.tt.labelSmall?.copyWith(color: context.cs.onSurfaceVariant),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _HourlyCard extends StatelessWidget {
  const _HourlyCard({required this.values, required this.hasData});
  final List<double> values;
  final bool hasData;

  @override
  Widget build(BuildContext context) {
    final cs = context.cs;
    final tl = context.tl;
    // 2-Stunden-Blöcke
    final blocks = List.generate(12, (i) => values[i * 2] + values[i * 2 + 1]);
    final maxV = blocks.fold(0.0, math.max);
    final peak = maxV <= 0 ? -1 : blocks.indexOf(maxV);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            peak < 0
                ? 'Noch keine Daten im Zeitraum.'
                : 'Am meisten trinkst du zwischen ${peak * 2} und ${peak * 2 + 2} Uhr.',
            style: context.tt.bodyMedium,
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 90,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < 12; i++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: maxV <= 0 ? 0.04 : math.max(0.04, blocks[i] / maxV)),
                        duration: Duration(milliseconds: 500 + i * 40),
                        curve: Curves.easeOutBack,
                        builder: (_, v, _) => FractionallySizedBox(
                          heightFactor: v.clamp(0.0, 1.0),
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(6),
                              gradient: LinearGradient(
                                begin: Alignment.bottomCenter,
                                end: Alignment.topCenter,
                                colors: i == peak
                                    ? [tl.waterBottom, tl.waterTop]
                                    : [cs.primary.withValues(alpha: 0.25), cs.primary.withValues(alpha: 0.4)],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              for (final h in ['0', '6', '12', '18', '24'])
                Expanded(
                  child: Text(
                    h,
                    textAlign: h == '0' ? TextAlign.left : (h == '24' ? TextAlign.right : TextAlign.center),
                    style: context.tt.labelSmall?.copyWith(color: cs.onSurfaceVariant),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _WeekdayCard extends StatelessWidget {
  const _WeekdayCard({required this.values});
  final List<double> values;

  @override
  Widget build(BuildContext context) {
    final cs = context.cs;
    final maxV = values.fold(0.0, math.max);
    final best = maxV <= 0 ? -1 : values.indexOf(maxV);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            best < 0 ? 'Noch keine Daten.' : 'Dein stärkster Tag: ${weekdayLong[best]}',
            style: context.tt.bodyMedium,
          ),
          const SizedBox(height: 14),
          for (var i = 0; i < 7; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  SizedBox(width: 30, child: Text(weekdayShort[i], style: context.tt.labelMedium)),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: maxV <= 0 ? 0 : values[i] / maxV),
                        duration: Duration(milliseconds: 600 + i * 60),
                        curve: Curves.easeOutCubic,
                        builder: (_, v, _) => LinearProgressIndicator(
                          value: v,
                          minHeight: 12,
                          backgroundColor: cs.primary.withValues(alpha: 0.08),
                          color: i == best ? context.tl.waterBottom : cs.primary.withValues(alpha: 0.5),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 64,
                    child: Text(
                      formatMl(values[i].round()),
                      textAlign: TextAlign.right,
                      style: context.tt.labelMedium?.copyWith(color: cs.onSurfaceVariant),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Liste der Tage im Zeitraum – ein Tipp öffnet den Tag zum Bearbeiten/Nachtragen.
class _DayList extends StatelessWidget {
  const _DayList({required this.days, required this.today});
  final List<DayStat> days;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final cs = context.cs;
    final tl = context.tl;
    if (days.isEmpty) {
      return AppCard(child: Text('Dieser Zeitraum liegt in der Zukunft.', style: context.tt.bodyMedium));
    }
    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        children: [
          for (final d in days)
            InkWell(
              onTap: () => showDaySheet(context, d.day),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                child: Row(
                  children: [
                    SizedBox(
                      width: 104,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            d.day == startOfDay(today) ? 'Heute' : weekdayLong[d.day.weekday - 1],
                            style: context.tt.labelLarge,
                          ),
                          Text(
                            '${d.day.day}.${d.day.month}.',
                            style: context.tt.labelSmall?.copyWith(color: cs.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: d.progress.clamp(0.0, 1.0),
                          minHeight: 10,
                          backgroundColor: cs.primary.withValues(alpha: 0.08),
                          color: d.reached ? tl.waterBottom : tl.waterTop.withValues(alpha: 0.7),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 76,
                      child: Text(
                        formatMl(d.total),
                        textAlign: TextAlign.right,
                        style: context.tt.labelLarge?.copyWith(color: d.reached ? tl.success : cs.onSurface),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Icon(Icons.edit_rounded, size: 16, color: cs.onSurfaceVariant),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
