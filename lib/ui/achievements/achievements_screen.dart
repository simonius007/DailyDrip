import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format.dart';
import '../../logic/achievements.dart';
import '../../state/providers.dart';
import '../../theme/app_theme.dart';
import '../common.dart';

class AchievementsScreen extends ConsumerWidget {
  const AchievementsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ctx = ref.watch(achievementContextProvider);
    final all = Achievement.all;
    final unlocked = all.where((a) => a.unlocked(ctx)).length;
    final sorted = [...all]
      ..sort((a, b) {
        final ua = a.unlocked(ctx) ? 0 : 1, ub = b.unlocked(ctx) ? 0 : 1;
        if (ua != ub) return ua - ub;
        double frac(Achievement x) {
          final (c, t) = x.progress(ctx);
          return c / t;
        }

        return frac(b).compareTo(frac(a));
      });

    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        SliverSafeArea(
          bottom: false,
          sliver: SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            sliver: SliverToBoxAdapter(
              child: Text('Erfolge', style: context.tt.headlineMedium).animate().fadeIn().slideY(begin: -0.2),
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          sliver: SliverToBoxAdapter(
            child: _Header(unlocked: unlocked, total: all.length, totalMl: ctx.totalMl, days: ctx.activeDays),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 120),
          sliver: SliverGrid(
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 220,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              mainAxisExtent: 196,
            ),
            delegate: SliverChildBuilderDelegate(
              childCount: sorted.length,
              (context, i) => _Badge(achievement: sorted[i], ctx: ctx)
                  .animate()
                  .fadeIn(delay: (40 * i).ms, duration: 350.ms)
                  .scale(begin: const Offset(0.85, 0.85), curve: Curves.easeOutBack),
            ),
          ),
        ),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.unlocked, required this.total, required this.totalMl, required this.days});
  final int unlocked, total, totalMl, days;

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
        children: [
          SizedBox.square(
            dimension: 86,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: total == 0 ? 0 : unlocked / total),
              duration: const Duration(milliseconds: 1200),
              curve: Curves.easeOutCubic,
              builder: (_, v, _) => Stack(
                fit: StackFit.expand,
                children: [
                  CircularProgressIndicator(
                    value: v,
                    strokeWidth: 9,
                    strokeCap: StrokeCap.round,
                    color: Colors.white,
                    backgroundColor: Colors.white.withValues(alpha: 0.22),
                  ),
                  Center(
                    child: Text('$unlocked/$total', style: context.tt.titleLarge?.copyWith(color: Colors.white)),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Deine Sammlung', style: context.tt.titleMedium?.copyWith(color: Colors.white)),
                const SizedBox(height: 6),
                Text(
                  '${formatLiters(totalMl)} getrunken\nan $days ${days == 1 ? 'Tag' : 'Tagen'} getrackt',
                  style: context.tt.bodyMedium?.copyWith(color: Colors.white.withValues(alpha: 0.9), height: 1.4),
                ),
              ],
            ),
          ),
        ],
      ),
    ).animate().fadeIn(duration: 400.ms).slideY(begin: 0.1);
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.achievement, required this.ctx});
  final Achievement achievement;
  final AchievementContext ctx;

  @override
  Widget build(BuildContext context) {
    final a = achievement;
    final done = a.unlocked(ctx);
    final (cur, target) = a.progress(ctx);
    final frac = (cur / target).clamp(0.0, 1.0);
    final cs = context.cs;
    final grey = cs.onSurfaceVariant.withValues(alpha: 0.5);

    Widget icon = Container(
      width: 64,
      height: 64,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: done
            ? LinearGradient(
                colors: [Color.alphaBlend(Colors.white.withValues(alpha: 0.3), a.color), a.color],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              )
            : null,
        color: done ? null : cs.onSurface.withValues(alpha: 0.06),
        boxShadow: done
            ? [BoxShadow(color: a.color.withValues(alpha: 0.4), blurRadius: 18, offset: const Offset(0, 6))]
            : null,
      ),
      child: Icon(done ? a.icon : Icons.lock_rounded, color: done ? Colors.white : grey, size: 30),
    );
    if (done) {
      icon = icon
          .animate(onPlay: (c) => c.repeat(), delay: (math.Random(a.id.hashCode).nextInt(3000)).ms)
          .shimmer(duration: 1600.ms, delay: 4000.ms, color: Colors.white.withValues(alpha: 0.6));
    }

    return AppCard(
      padding: const EdgeInsets.all(16),
      onTap: () => _showDetail(context, done, cur, target),
      child: Column(
        children: [
          icon,
          const SizedBox(height: 12),
          Text(
            a.title,
            style: context.tt.titleSmall,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          Expanded(
            child: Text(
              a.description,
              style: context.tt.labelSmall?.copyWith(color: cs.onSurfaceVariant, height: 1.3),
              textAlign: TextAlign.center,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (done)
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.verified_rounded, size: 16, color: a.color),
                const SizedBox(width: 4),
                Text(
                  'Geschafft',
                  style: context.tt.labelSmall?.copyWith(color: a.color, fontWeight: FontWeight.w800),
                ),
              ],
            )
          else
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: frac,
                minHeight: 6,
                color: a.color,
                backgroundColor: a.color.withValues(alpha: 0.12),
              ),
            ),
        ],
      ),
    );
  }

  void _showDetail(BuildContext context, bool done, num cur, num target) {
    final a = achievement;
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        icon: Icon(done ? a.icon : Icons.lock_rounded, color: a.color, size: 40),
        title: Text(a.title),
        content: Text('${a.description}\n\nFortschritt: ${_fmt(cur)} / ${_fmt(target)}', textAlign: TextAlign.center),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Schön'))],
      ),
    );
  }

  String _fmt(num n) => n is int || n == n.roundToDouble() ? formatInt(n) : n.toStringAsFixed(1).replaceAll('.', ',');
}

/// Dialog, wenn neue Erfolge freigeschaltet wurden.
Future<void> showUnlockedDialog(BuildContext context, List<Achievement> list) {
  return showGeneralDialog(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Erfolg',
    transitionDuration: const Duration(milliseconds: 450),
    pageBuilder: (_, _, _) => const SizedBox.shrink(),
    transitionBuilder: (context, anim, _, _) {
      final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutBack);
      return ScaleTransition(
        scale: curved,
        child: FadeTransition(
          opacity: anim,
          child: AlertDialog(
            title: Text(
              list.length == 1 ? 'Erfolg freigeschaltet!' : '${list.length} Erfolge freigeschaltet!',
              textAlign: TextAlign.center,
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final a in list.take(4))
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        IconBubble(a.icon, color: a.color, filled: true),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(a.title, style: context.tt.titleSmall),
                              Text(a.description, style: context.tt.bodySmall),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                if (list.length > 4) Text('… und ${list.length - 4} weitere'),
              ],
            ),
            actions: [FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Weiter so!'))],
          ),
        ),
      );
    },
  );
}
