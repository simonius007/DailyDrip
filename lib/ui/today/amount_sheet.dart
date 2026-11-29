import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/format.dart';
import '../../theme/app_theme.dart';
import '../common.dart';

class AmountResult {
  const AmountResult(this.ml, this.time);
  final int ml;
  final DateTime time;
}

/// Bottom-Sheet zum Eintragen oder Bearbeiten einer Menge inkl. Uhrzeit.
Future<AmountResult?> showAmountSheet(
  BuildContext context, {
  int initialMl = 250,
  DateTime? initialTime,
  String title = 'Eigene Menge',
  String confirmLabel = 'Hinzufügen',
}) {
  return showModalBottomSheet<AmountResult>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _AmountSheet(
      initialMl: initialMl,
      initialTime: initialTime ?? DateTime.now(),
      title: title,
      confirmLabel: confirmLabel,
    ),
  );
}

class _AmountSheet extends StatefulWidget {
  const _AmountSheet({
    required this.initialMl,
    required this.initialTime,
    required this.title,
    required this.confirmLabel,
  });
  final int initialMl;
  final DateTime initialTime;
  final String title;
  final String confirmLabel;

  @override
  State<_AmountSheet> createState() => _AmountSheetState();
}

class _AmountSheetState extends State<_AmountSheet> {
  late int _ml = widget.initialMl;
  late DateTime _time = widget.initialTime;

  static const _presets = [100, 150, 200, 250, 330, 400, 500, 750, 1000];
  static const _min = 10, _max = 2000;

  void _set(int v) {
    final n = v.clamp(_min, _max);
    if (n != _ml) {
      HapticFeedback.selectionClick();
      setState(() => _ml = n);
    }
  }

  Future<void> _pickTime() async {
    final t = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(_time));
    if (t != null) setState(() => _time = DateTime(_time.year, _time.month, _time.day, t.hour, t.minute));
  }

  @override
  Widget build(BuildContext context) {
    final cs = context.cs;
    final isToday = isSameDay(_time, DateTime.now());
    return Padding(
      padding: EdgeInsets.fromLTRB(24, 0, 24, 24 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(widget.title, style: context.tt.titleLarge, textAlign: TextAlign.center),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _RoundButton(icon: Icons.remove_rounded, onTap: () => _set(_ml - (_ml > 100 ? 50 : 10))),
              Expanded(
                child: Column(
                  children: [
                    AnimatedMl(
                      _ml,
                      duration: const Duration(milliseconds: 250),
                      style: context.tt.displayMedium?.copyWith(color: cs.primary, height: 1),
                    ),
                    Text('Milliliter', style: context.tt.labelLarge?.copyWith(color: cs.onSurfaceVariant)),
                  ],
                ),
              ),
              _RoundButton(icon: Icons.add_rounded, onTap: () => _set(_ml + (_ml >= 100 ? 50 : 10))),
            ],
          ),
          const SizedBox(height: 12),
          Slider(
            value: _ml.toDouble().clamp(_min.toDouble(), 1500),
            min: _min.toDouble(),
            max: 1500,
            divisions: 149,
            onChanged: (v) => _set((v / 10).round() * 10),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              for (final (i, p) in _presets.indexed)
                ChoiceChip(
                  label: Text(formatMl(p)),
                  selected: _ml == p,
                  onSelected: (_) => _set(p),
                ).animate().fadeIn(delay: (30 * i).ms).scale(begin: const Offset(0.8, 0.8)),
            ],
          ),
          const SizedBox(height: 16),
          ListTile(
            onTap: _pickTime,
            tileColor: cs.surfaceContainerHigh,
            leading: const Icon(Icons.schedule_rounded),
            title: Text(
              isToday
                  ? 'Heute, ${formatMinutes(_time.hour * 60 + _time.minute)} Uhr'
                  : '${weekdayShort[_time.weekday - 1]}, ${_time.day}.${_time.month}. · ${formatMinutes(_time.hour * 60 + _time.minute)} Uhr',
            ),
            trailing: const Icon(Icons.edit_rounded, size: 18),
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: () => Navigator.pop(context, AmountResult(_ml, _time)),
            icon: const Icon(Icons.water_drop_rounded),
            label: Text('${widget.confirmLabel} · ${formatMl(_ml)}'),
          ),
        ],
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: Container(
        width: 56,
        height: 56,
        decoration: BoxDecoration(color: context.cs.surfaceContainerHighest, shape: BoxShape.circle),
        child: Icon(icon, color: context.cs.primary),
      ),
    );
  }
}
