import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../core/format.dart';
import '../../data/models.dart';
import '../../state/providers.dart';
import '../../theme/app_theme.dart';
import '../common.dart';

/// Gefäße für die Schnelleingabe verwalten (hinzufügen, bearbeiten, sortieren).
class CupsEditor extends ConsumerWidget {
  const CupsEditor({super.key});

  Future<void> _save(WidgetRef ref, List<Cup> cups) =>
      ref.read(settingsProvider.notifier).update((s) => s.copyWith(cups: cups));

  Future<void> _edit(BuildContext context, WidgetRef ref, {Cup? cup}) async {
    final result = await showModalBottomSheet<Cup>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _CupForm(cup: cup),
    );
    if (result == null) return;
    final cups = [...ref.read(settingsProvider).cups];
    final i = cups.indexWhere((c) => c.id == result.id);
    if (i >= 0) {
      cups[i] = result;
    } else {
      // Neue Gefäße landen automatisch im Widget, solange dort Platz ist.
      final room = cups.where((c) => c.starred).length < Cup.maxStarred;
      cups.add(result.copyWith(starred: room));
    }
    await _save(ref, cups);
  }

  void _toggleStar(BuildContext context, WidgetRef ref, List<Cup> cups, int i) {
    final c = cups[i];
    if (!c.starred && cups.where((c) => c.starred).length >= Cup.maxStarred) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Im Widget ist Platz für ${Cup.maxStarred} Gefäße – entferne erst einen Stern.')),
        );
      return;
    }
    _save(ref, [...cups]..[i] = c.copyWith(starred: !c.starred));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cups = ref.watch(settingsProvider.select((s) => s.cups));
    return Scaffold(
      appBar: AppBar(title: const Text('Gefäße')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(context, ref),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Gefäß'),
      ).animate().scale(curve: Curves.easeOutBack),
      body: ReorderableListView.builder(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
        itemCount: cups.length,
        header: Padding(
          padding: const EdgeInsets.only(bottom: 16, left: 4, right: 4),
          child: Text(
            'Lege beliebig viele Gefäße an. Mit dem Stern wählst du bis zu ${Cup.maxStarred} fürs Widget aus. '
            'Gedrückt halten zum Sortieren, wischen zum Löschen.',
            style: context.tt.bodyMedium?.copyWith(color: context.cs.onSurfaceVariant),
          ),
        ),
        onReorderItem: (from, to) {
          final list = [...cups];
          list.insert(to, list.removeAt(from));
          _save(ref, list);
        },
        itemBuilder: (context, i) {
          final c = cups[i];
          return Dismissible(
            key: ValueKey(c.id),
            direction: cups.length > 1 ? DismissDirection.endToStart : DismissDirection.none,
            background: Container(
              alignment: Alignment.centerRight,
              padding: const EdgeInsets.only(right: 24),
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(color: context.cs.errorContainer, borderRadius: BorderRadius.circular(22)),
              child: Icon(Icons.delete_rounded, color: context.cs.onErrorContainer),
            ),
            onDismissed: (_) => _save(ref, [...cups]..removeAt(i)),
            child: Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: AppCard(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                onTap: () => _edit(context, ref, cup: c),
                child: Row(
                  children: [
                    IconBubble(c.icon, filled: true),
                    const SizedBox(width: 14),
                    Expanded(child: Text(c.name, style: context.tt.titleMedium)),
                    Text(formatMl(c.ml), style: context.tt.titleMedium?.copyWith(color: context.cs.primary)),
                    IconButton(
                      tooltip: c.starred ? 'Aus dem Widget nehmen' : 'Im Widget zeigen',
                      onPressed: () => _toggleStar(context, ref, cups, i),
                      icon: AnimatedSwitcher(
                        duration: 250.ms,
                        transitionBuilder: (child, a) => ScaleTransition(
                          scale: CurvedAnimation(parent: a, curve: Curves.easeOutBack),
                          child: child,
                        ),
                        child: Icon(
                          c.starred ? Icons.star_rounded : Icons.star_outline_rounded,
                          key: ValueKey(c.starred),
                          color: c.starred ? const Color(0xFFFFB938) : context.cs.onSurfaceVariant,
                        ),
                      ),
                    ),
                    Icon(Icons.drag_indicator_rounded, color: context.cs.onSurfaceVariant),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _CupForm extends StatefulWidget {
  const _CupForm({this.cup});
  final Cup? cup;

  @override
  State<_CupForm> createState() => _CupFormState();
}

class _CupFormState extends State<_CupForm> {
  late final _name = TextEditingController(text: widget.cup?.name ?? '');
  late int _ml = widget.cup?.ml ?? 300;
  late String _icon = widget.cup?.iconKey ?? 'glass';

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = context.cs;
    return Padding(
      padding: EdgeInsets.fromLTRB(24, 0, 24, 24 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.cup == null ? 'Neues Gefäß' : 'Gefäß bearbeiten',
            style: context.tt.titleLarge,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _name,
            textCapitalization: TextCapitalization.sentences,
            maxLength: 14,
            decoration: InputDecoration(
              labelText: 'Name',
              hintText: 'z. B. Lieblingsflasche',
              filled: true,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: AnimatedMl(
              _ml,
              format: (v) => formatMl(v),
              duration: 200.ms,
              style: context.tt.headlineMedium?.copyWith(color: cs.primary),
            ),
          ),
          Slider(
            value: _ml.toDouble(),
            min: 50,
            max: 1500,
            divisions: 145,
            onChanged: (v) => setState(() => _ml = (v / 10).round() * 10),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            alignment: WrapAlignment.center,
            children: [
              for (final e in cupIcons.entries)
                Pressable(
                  onTap: () => setState(() => _icon = e.key),
                  child: AnimatedContainer(
                    duration: 200.ms,
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: _icon == e.key ? cs.primary : cs.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(e.value, color: _icon == e.key ? cs.onPrimary : cs.primary),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: () {
              final name = _name.text.trim().isEmpty ? formatMl(_ml) : _name.text.trim();
              Navigator.pop(context, Cup(
                  id: widget.cup?.id ?? const Uuid().v4(),
                  name: name,
                  ml: _ml,
                  iconKey: _icon,
                  starred: widget.cup?.starred ?? false,
                ),);
            },
            child: const Text('Speichern'),
          ),
        ],
      ),
    );
  }
}
