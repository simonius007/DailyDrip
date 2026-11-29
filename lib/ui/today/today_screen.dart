import 'dart:math' as math;

import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format.dart';
import '../../data/models.dart';
import '../../logic/tips.dart';
import '../../state/providers.dart';
import '../../theme/app_theme.dart';
import '../common.dart';
import '../settings/cups_editor.dart';
import 'amount_sheet.dart';
import 'entry_tile.dart';
import 'water_orb.dart';

class TodayScreen extends ConsumerStatefulWidget {
  const TodayScreen({super.key});

  @override
  ConsumerState<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends ConsumerState<TodayScreen> {
  final _confetti = ConfettiController(duration: const Duration(milliseconds: 1400));
  int _splash = 0;
  final _floating = <_FloatingLabel>[];
  int _floatingId = 0;

  @override
  void dispose() {
    _confetti.dispose();
    super.dispose();
  }

  Future<void> _add(int ml, {DateTime? time}) async {
    haptic(ref);
    final before = ref.read(todayProvider);
    setState(() {
      _splash++;
      _floating.add(_FloatingLabel(_floatingId++, '+${formatMl(ml)}'));
    });
    await ref.read(waterDataProvider.notifier).add(ml, time: time);
    final after = ref.read(todayProvider);
    if (!before.reached && after.reached) {
      haptic(ref, strong: true);
      _confetti.play();
      if (mounted) showAppSnack(context, 'Tagesziel erreicht – stark! 🎉', icon: Icons.emoji_events_rounded);
    }
  }

  Future<void> _custom() async {
    final r = await showAmountSheet(context, initialMl: ref.read(settingsProvider).defaultCupMl);
    if (r != null) await _add(r.ml, time: r.time);
  }

  @override
  Widget build(BuildContext context) {
    final today = ref.watch(todayProvider);
    final settings = ref.watch(settingsProvider);
    final streak = ref.watch(streakProvider);
    final cs = context.cs;
    final width = MediaQuery.sizeOf(context).width;
    final orbSize = math.min(width * 0.74, 310.0);
    final now = DateTime.now();

    return Stack(
      children: [
        CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            SliverSafeArea(
              bottom: false,
              sliver: SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                sliver: SliverToBoxAdapter(
                  child: _Header(name: settings.name, streak: streak.current, now: now),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(top: 18),
                child: Center(
                  child: Stack(
                    clipBehavior: Clip.none,
                    alignment: Alignment.center,
                    children: [
                      Pressable(
                        scale: 0.97,
                        onTap: () => _add(ref.read(waterDataProvider).lastAmountMl),
                        onLongPress: _custom,
                        child: WaterOrb(
                          progress: today.progress,
                          size: orbSize,
                          splash: _splash,
                          contentBuilder: (context, color, inWater) => _OrbContent(today: today, color: color),
                        ),
                      ),
                      for (final f in _floating)
                        Positioned(
                          key: ValueKey(f.id),
                          top: orbSize * 0.18,
                          child: IgnorePointer(
                            child: Text(f.text, style: context.tt.titleLarge?.copyWith(color: cs.primary))
                                .animate(
                                  onComplete: (_) {
                                    if (mounted) setState(() => _floating.remove(f));
                                  },
                                )
                                .fadeIn(duration: 150.ms)
                                .moveY(begin: 10, end: -50, duration: 900.ms, curve: Curves.easeOutCubic)
                                .then()
                                .fadeOut(duration: 250.ms),
                          ),
                        ),
                    ],
                  ),
                ).animate().fadeIn(duration: 600.ms).scale(begin: const Offset(0.9, 0.9), curve: Curves.easeOutBack),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
              sliver: SliverToBoxAdapter(child: _StatusLine(today: today)),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              sliver: SliverList.list(
                children: [
                  SectionTitle(
                    'Schnell hinzufügen',
                    trailing: IconButton(
                      tooltip: 'Gefäße bearbeiten',
                      icon: const Icon(Icons.tune_rounded),
                      onPressed: () =>
                          Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CupsEditor())),
                    ),
                  ),
                  _QuickAddGrid(cups: settings.cups, onAdd: _add, onCustom: _custom),
                  const SizedBox(height: 16),
                  _BoostRow(today: today, boostMl: settings.boostMl),
                  const SizedBox(height: 16),
                  _TipCard(tip: tipOfTheDay(today.day)),
                  SectionTitle(
                    'Heute getrunken',
                    trailing: today.entries.isEmpty
                        ? null
                        : Text(
                            '${today.entries.length} ${today.entries.length == 1 ? 'Eintrag' : 'Einträge'}',
                            style: context.tt.labelLarge?.copyWith(color: cs.onSurfaceVariant),
                          ),
                  ),
                  if (today.entries.isEmpty)
                    _EmptyDay()
                  else
                    for (final (i, e) in today.entries.indexed)
                      EntryTile(key: ValueKey(e.id), entry: e)
                          .animate()
                          .fadeIn(delay: (40 * math.min(i, 8)).ms, duration: 300.ms)
                          .slideX(begin: 0.08, curve: Curves.easeOutCubic),
                  const SizedBox(height: 120),
                ],
              ),
            ),
          ],
        ),
        Align(
          alignment: Alignment.topCenter,
          child: ConfettiWidget(
            confettiController: _confetti,
            blastDirectionality: BlastDirectionality.explosive,
            numberOfParticles: 28,
            maxBlastForce: 28,
            minBlastForce: 10,
            gravity: 0.25,
            emissionFrequency: 0.04,
            colors: [
              context.tl.waterTop,
              context.tl.waterBottom,
              cs.primary,
              context.tl.success,
              context.tl.warmth,
              Colors.white,
            ],
          ),
        ),
      ],
    );
  }
}

class _FloatingLabel {
  _FloatingLabel(this.id, this.text);
  final int id;
  final String text;
}

class _Header extends StatelessWidget {
  const _Header({required this.name, required this.streak, required this.now});
  final String name;
  final int streak;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final cs = context.cs;
    final greeting = name.trim().isEmpty ? greetingFor(now) : '${greetingFor(now)}, ${name.trim()}';
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${weekdayLong[now.weekday - 1]}, ${now.day}. ${monthShort[now.month - 1]}'.toUpperCase(),
                style: context.tt.labelMedium?.copyWith(
                  color: cs.primary,
                  letterSpacing: 1.4,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(greeting, style: context.tt.headlineMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
            ],
          ).animate().fadeIn(duration: 500.ms).slideY(begin: -0.2),
        ),
        _StreakBadge(streak: streak),
      ],
    );
  }
}

class _StreakBadge extends StatelessWidget {
  const _StreakBadge({required this.streak});
  final int streak;

  @override
  Widget build(BuildContext context) {
    final active = streak > 0;
    final color = active ? context.tl.warmth : context.cs.onSurfaceVariant;
    return Tooltip(
      message: 'Tage in Folge mit erreichtem Ziel',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: context.isDark ? 0.18 : 0.12),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.local_fire_department_rounded, color: color, size: 22)
                .animate(onPlay: (c) => active ? c.repeat(reverse: true) : null)
                .scaleXY(begin: 1, end: 1.15, duration: 900.ms, curve: Curves.easeInOut),
            const SizedBox(width: 6),
            Text('$streak', style: context.tt.titleMedium?.copyWith(color: color)),
          ],
        ),
      ),
    ).animate().fadeIn(delay: 200.ms).scale(begin: const Offset(0.6, 0.6), curve: Curves.easeOutBack);
  }
}

class _OrbContent extends StatelessWidget {
  const _OrbContent({required this.today, required this.color});
  final TodaySummary today;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final pct = (today.progress * 100).round();
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          today.reached ? Icons.emoji_events_rounded : Icons.water_drop_rounded,
          color: color.withValues(alpha: 0.85),
          size: 26,
        ),
        const SizedBox(height: 4),
        AnimatedMl(
          today.total,
          style: context.tt.displayMedium?.copyWith(color: color, height: 1.05, fontWeight: FontWeight.w800),
        ),
        Text(
          'von ${formatMl(today.goal)}',
          style: context.tt.titleSmall?.copyWith(color: color.withValues(alpha: 0.8)),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(color: color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(12)),
          child: AnimatedMl(
            pct,
            format: (v) => '${v.round()} %',
            style: context.tt.labelLarge?.copyWith(color: color),
          ),
        ),
      ],
    );
  }
}

class _StatusLine extends StatelessWidget {
  const _StatusLine({required this.today});
  final TodaySummary today;

  @override
  Widget build(BuildContext context) {
    final cs = context.cs;
    final diff = today.total - today.expected;
    late final String text;
    late final IconData icon;
    late final Color color;
    if (today.reached) {
      text = today.total >= today.goal * 1.25
          ? 'Übererfüllt! Mehr als genug für heute.'
          : 'Ziel erreicht – du bist super hydriert!';
      icon = Icons.check_circle_rounded;
      color = context.tl.success;
    } else if (today.total == 0) {
      text = 'Starte mit einem Glas · Ziel ${formatMl(today.goal)}';
      icon = Icons.water_drop_rounded;
      color = context.cs.primary;
    } else if (diff >= -100) {
      text = 'Im Plan · noch ${formatMl(today.remaining)}';
      icon = Icons.trending_up_rounded;
      color = context.tl.success;
    } else {
      text = '${formatMl(-diff)} hinter dem Plan · noch ${formatMl(today.remaining)}';
      icon = Icons.schedule_rounded;
      color = context.tl.warmth;
    }
    return Center(
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 400),
        transitionBuilder: (c, a) => FadeTransition(
          opacity: a,
          child: SizeTransition(sizeFactor: a, axis: Axis.horizontal, child: c),
        ),
        child: Container(
          key: ValueKey(text),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: color.withValues(alpha: context.isDark ? 0.16 : 0.11),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 8),
              Flexible(
                child: Text(text, style: context.tt.labelLarge?.copyWith(color: cs.onSurface)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickAddGrid extends StatelessWidget {
  const _QuickAddGrid({required this.cups, required this.onAdd, required this.onCustom});
  final List<Cup> cups;
  final void Function(int ml) onAdd;
  final VoidCallback onCustom;

  @override
  Widget build(BuildContext context) {
    final items = [
      for (final c in cups) _CupButton(icon: c.icon, label: formatMl(c.ml), sub: c.name, onTap: () => onAdd(c.ml)),
    ];
    return LayoutBuilder(
      builder: (context, c) {
        const spacing = 10.0;
        final perRow = c.maxWidth > 520 ? 6 : (items.length <= 4 ? items.length : (items.length == 6 ? 3 : 4));
        final w = (c.maxWidth - spacing * (perRow - 1)) / perRow;
        return Column(
          children: [
            Wrap(
              spacing: spacing,
              runSpacing: spacing,
              children: [
                for (final (i, item) in items.indexed)
                  SizedBox(width: w, child: item)
                      .animate()
                      .fadeIn(delay: (60 * i).ms, duration: 350.ms)
                      .slideY(begin: 0.3, curve: Curves.easeOutBack),
              ],
            ),
            const SizedBox(height: spacing),
            _CustomAmountButton(onTap: onCustom)
                .animate()
                .fadeIn(delay: (60 * items.length).ms, duration: 350.ms)
                .slideY(begin: 0.3, curve: Curves.easeOutBack),
          ],
        );
      },
    );
  }
}

class _CustomAmountButton extends StatelessWidget {
  const _CustomAmountButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = context.cs;
    return Pressable(
      scale: 0.97,
      onTap: onTap,
      child: Container(
        height: 54,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: cs.primary.withValues(alpha: 0.35), width: 1.5),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.add_rounded, color: cs.primary),
            const SizedBox(width: 8),
            Text('Eigene Menge oder Uhrzeit', style: context.tt.labelLarge?.copyWith(color: cs.primary)),
          ],
        ),
      ),
    );
  }
}

class _CupButton extends StatelessWidget {
  const _CupButton({required this.icon, required this.label, required this.sub, required this.onTap});
  final IconData icon;
  final String label;
  final String sub;
  final VoidCallback onTap;
  final bool outlined = false;

  @override
  Widget build(BuildContext context) {
    final cs = context.cs;
    return Pressable(
      onTap: onTap,
      child: Container(
        height: 104,
        decoration: BoxDecoration(
          color: outlined ? Colors.transparent : context.tl.card,
          borderRadius: BorderRadius.circular(24),
          border: outlined
              ? Border.all(color: cs.primary.withValues(alpha: 0.35), width: 1.5)
              : (context.isDark ? Border.all(color: Colors.white.withValues(alpha: 0.05)) : null),
          boxShadow: outlined || context.isDark
              ? null
              : [BoxShadow(color: cs.primary.withValues(alpha: 0.07), blurRadius: 18, offset: const Offset(0, 8))],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconBubble(icon, size: 38, filled: !outlined),
            const SizedBox(height: 8),
            Text(label, style: context.tt.labelLarge, maxLines: 1, overflow: TextOverflow.fade, softWrap: false),
            Text(
              sub,
              style: context.tt.labelSmall?.copyWith(color: cs.onSurfaceVariant),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

class _BoostRow extends ConsumerWidget {
  const _BoostRow({required this.today, required this.boostMl});
  final TodaySummary today;
  final int boostMl;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Row(
      children: [
        for (final (i, kind) in BoostKind.values.indexed) ...[
          if (i > 0) const SizedBox(width: 10),
          Expanded(
            child: _BoostChip(
              kind: kind,
              active: today.boosts.containsKey(kind),
              ml: today.boosts[kind] ?? boostMl,
              onTap: () {
                haptic(ref);
                ref.read(waterDataProvider.notifier).toggleBoost(today.day, kind);
              },
            ),
          ),
        ],
      ],
    );
  }
}

class _BoostChip extends StatelessWidget {
  const _BoostChip({required this.kind, required this.active, required this.ml, required this.onTap});
  final BoostKind kind;
  final bool active;
  final int ml;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = kind == BoostKind.heat ? context.tl.warmth : context.tl.success;
    return Pressable(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: active ? color.withValues(alpha: context.isDark ? 0.22 : 0.14) : context.tl.card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: active ? color : context.cs.outlineVariant.withValues(alpha: 0.4), width: 1.4),
        ),
        child: Row(
          children: [
            AnimatedRotation(
              turns: active ? 1 : 0,
              duration: const Duration(milliseconds: 500),
              curve: Curves.easeOutBack,
              child: Icon(kind.icon, color: active ? color : context.cs.onSurfaceVariant),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(kind == BoostKind.sport ? 'Sporttag' : 'Hitzetag', style: context.tt.labelLarge),
                  Text(
                    active ? '+${formatMl(ml)} aktiv' : '+${formatMl(ml)} Ziel',
                    style: context.tt.labelSmall?.copyWith(color: context.cs.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
              child: Icon(
                active ? Icons.check_circle_rounded : Icons.add_circle_outline_rounded,
                key: ValueKey(active),
                color: active ? color : context.cs.onSurfaceVariant,
                size: 20,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TipCard extends StatelessWidget {
  const _TipCard({required this.tip});
  final HydrationTip tip;

  @override
  Widget build(BuildContext context) {
    final tl = context.tl;
    return AppCard(
      gradient: LinearGradient(
        colors: [tl.waterTop, tl.waterBottom],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.22),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(Icons.lightbulb_rounded, color: Colors.white),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Tipp des Tages · ${tip.title}', style: context.tt.titleSmall?.copyWith(color: Colors.white)),
                const SizedBox(height: 4),
                Text(
                  tip.text,
                  style: context.tt.bodyMedium?.copyWith(color: Colors.white.withValues(alpha: 0.92), height: 1.35),
                ),
              ],
            ),
          ),
        ],
      ),
    ).animate().fadeIn(delay: 250.ms, duration: 500.ms).slideY(begin: 0.15);
  }
}

class _EmptyDay extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final cs = context.cs;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Column(
        children: [
          Icon(Icons.water_drop_outlined, size: 48, color: cs.primary.withValues(alpha: 0.5))
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .moveY(begin: -4, end: 4, duration: 1400.ms, curve: Curves.easeInOut),
          const SizedBox(height: 12),
          Text('Noch nichts getrunken', style: context.tt.titleSmall),
          const SizedBox(height: 4),
          Text(
            'Tippe auf die Kugel oder ein Gefäß.\nLange drücken für eine eigene Menge.',
            textAlign: TextAlign.center,
            style: context.tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
