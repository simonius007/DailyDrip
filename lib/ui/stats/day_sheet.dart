import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format.dart';
import '../../state/providers.dart';
import '../../theme/app_theme.dart';
import '../today/amount_sheet.dart';
import '../today/entry_tile.dart';

/// Detailansicht eines Tages – auch zum Nachtragen vergessener Getränke.
Future<void> showDaySheet(BuildContext context, DateTime day) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _DaySheet(day: startOfDay(day)),
  );
}

class _DaySheet extends ConsumerWidget {
  const _DaySheet({required this.day});
  final DateTime day;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(statsProvider);
    final data = ref.watch(waterDataProvider);
    final s = stats.dayStat(day);
    final entries = data.entriesOn(dayKey(day)).reversed.toList();
    final cs = context.cs;
    final isFuture = day.isAfter(startOfDay(DateTime.now()));

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.6,
      maxChildSize: 0.92,
      minChildSize: 0.4,
      builder: (context, controller) => ListView(
        controller: controller,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
        children: [
          Text(
            '${weekdayLong[day.weekday - 1]}, ${day.day}. ${monthShort[day.month - 1]} ${day.year}',
            style: context.tt.titleLarge,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: s.progress.clamp(0, 1)),
              duration: const Duration(milliseconds: 900),
              curve: Curves.easeOutCubic,
              builder: (_, v, _) =>
                  LinearProgressIndicator(value: v, minHeight: 14, backgroundColor: cs.primary.withValues(alpha: 0.12)),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Text(formatMl(s.total), style: context.tt.titleMedium?.copyWith(color: cs.primary)),
              Text(' von ${formatMl(s.goal)}', style: context.tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
              const Spacer(),
              if (s.reached) Icon(Icons.check_circle_rounded, color: context.tl.success),
              const SizedBox(width: 4),
              Text('${(s.progress * 100).round()} %', style: context.tt.titleSmall),
            ],
          ),
          const SizedBox(height: 20),
          if (entries.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Text(
                'Keine Einträge an diesem Tag.',
                textAlign: TextAlign.center,
                style: context.tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
              ),
            )
          else
            for (final e in entries) EntryTile(key: ValueKey(e.id), entry: e),
          const SizedBox(height: 12),
          if (!isFuture)
            OutlinedButton.icon(
              onPressed: () async {
                final now = DateTime.now();
                final initial = isSameDay(day, now) ? now : DateTime(day.year, day.month, day.day, 12);
                final r = await showAmountSheet(
                  context,
                  initialTime: initial,
                  title: 'Getränk nachtragen',
                  confirmLabel: 'Nachtragen',
                  initialMl: ref.read(settingsProvider).defaultCupMl,
                );
                if (r != null) {
                  final t = DateTime(day.year, day.month, day.day, r.time.hour, r.time.minute);
                  await ref.read(waterDataProvider.notifier).add(r.ml, time: t);
                }
              },
              icon: const Icon(Icons.add_rounded),
              label: const Text('Getränk nachtragen'),
            ),
        ],
      ),
    );
  }
}
