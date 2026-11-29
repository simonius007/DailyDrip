import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format.dart';
import '../../data/models.dart';
import '../../state/providers.dart';
import '../../theme/app_theme.dart';
import '../common.dart';
import 'amount_sheet.dart';

/// Ein Eintrag im Tagesverlauf: wischen zum Löschen, tippen zum Bearbeiten.
class EntryTile extends ConsumerWidget {
  const EntryTile({super.key, required this.entry});
  final DrinkEntry entry;

  String _cupName(List<Cup> cups) {
    for (final c in cups) {
      if (c.ml == entry.amountMl) return c.name;
    }
    return entry.type.name;
  }

  Future<void> _edit(BuildContext context, WidgetRef ref) async {
    final r = await showAmountSheet(
      context,
      initialMl: entry.amountMl,
      initialTime: entry.time,
      title: 'Eintrag bearbeiten',
      confirmLabel: 'Speichern',
    );
    if (r != null) {
      await ref.read(waterDataProvider.notifier).updateEntry(entry.copyWith(amountMl: r.ml, time: r.time));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cups = ref.watch(settingsProvider.select((s) => s.cups));
    final cs = context.cs;
    return Dismissible(
      key: ValueKey(entry.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        decoration: BoxDecoration(color: cs.errorContainer, borderRadius: BorderRadius.circular(22)),
        child: Icon(Icons.delete_rounded, color: cs.onErrorContainer),
      ),
      onDismissed: (_) async {
        haptic(ref);
        final notifier = ref.read(waterDataProvider.notifier);
        await notifier.delete(entry);
        if (context.mounted) {
          showAppSnack(
            context,
            '${formatMl(entry.amountMl)} entfernt',
            icon: Icons.delete_outline_rounded,
            actionLabel: 'Rückgängig',
            onAction: () => notifier.restore(entry),
          );
        }
      },
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          onTap: () => _edit(context, ref),
          child: Row(
            children: [
              IconBubble(cupIconFor(cups, entry), color: entry.type.color),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(formatMl(entry.amountMl), style: context.tt.titleMedium),
                    Text(_cupName(cups), style: context.tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                  ],
                ),
              ),
              Text(
                '${formatMinutes(entry.time.hour * 60 + entry.time.minute)} Uhr',
                style: context.tt.labelLarge?.copyWith(color: cs.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

IconData cupIconFor(List<Cup> cups, DrinkEntry e) {
  for (final c in cups) {
    if (c.ml == e.amountMl) return c.icon;
  }
  return e.type.icon;
}
