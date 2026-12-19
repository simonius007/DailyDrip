import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format.dart';
import '../../data/models.dart';
import '../../logic/goal_calculator.dart';
import '../../services/notification_service.dart';
import '../../state/providers.dart';
import '../../theme/app_theme.dart';
import '../common.dart';
import '../today/water_orb.dart';

/// Einrichtung beim ersten Start: Profil → Tagesrhythmus → berechnetes Ziel.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _page = PageController();
  final _name = TextEditingController();
  int _index = 0;
  late AppSettings _s = ref.read(settingsProvider);

  static const _pages = 4;

  @override
  void dispose() {
    _page.dispose();
    _name.dispose();
    super.dispose();
  }

  void _next() {
    FocusScope.of(context).unfocus();
    if (_index < _pages - 1) {
      _page.nextPage(duration: const Duration(milliseconds: 550), curve: Curves.easeOutCubic);
    } else {
      _finish();
    }
  }

  Future<void> _finish() async {
    final s = _s.copyWith(onboardingDone: true, name: _name.text.trim());
    final settings = ref.read(settingsProvider.notifier);
    final data = ref.read(waterDataProvider.notifier);
    if (s.remindersEnabled) await NotificationService.requestPermission();
    // Erst das Ziel merken, dann umschalten – danach ist dieser Screen weg.
    await data.recordGoal(GoalCalculator.forSettings(s));
    await settings.replace(s);
  }

  @override
  Widget build(BuildContext context) {
    final cs = context.cs;
    final goal = GoalCalculator.forSettings(_s);
    return Scaffold(
      body: AmbientBackground(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
                child: Row(
                  children: [
                    for (var i = 0; i < _pages; i++)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 350),
                        curve: Curves.easeOutCubic,
                        margin: const EdgeInsets.only(right: 6),
                        height: 8,
                        width: i == _index ? 28 : 8,
                        decoration: BoxDecoration(
                          color: i <= _index ? cs.primary : cs.primary.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    const Spacer(),
                    if (_index > 0)
                      TextButton(
                        onPressed: () =>
                            _page.previousPage(duration: const Duration(milliseconds: 450), curve: Curves.easeOutCubic),
                        child: const Text('Zurück'),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: PageView(
                  controller: _page,
                  physics: const NeverScrollableScrollPhysics(),
                  onPageChanged: (i) => setState(() => _index = i),
                  children: [
                    _Welcome(),
                    _Profile(settings: _s, name: _name, onChanged: (s) => setState(() => _s = s)),
                    _Rhythm(settings: _s, onChanged: (s) => setState(() => _s = s)),
                    _Goal(settings: _s, goal: goal, onChanged: (s) => setState(() => _s = s)),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _next,
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 250),
                      child: Text(switch (_index) {
                        0 => 'Los geht\'s',
                        3 => 'Starten',
                        _ => 'Weiter',
                      }, key: ValueKey(_index)),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Welcome extends StatefulWidget {
  @override
  State<_Welcome> createState() => _WelcomeState();
}

class _WelcomeState extends State<_Welcome> {
  double _progress = 0;

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 400), () {
      if (mounted) setState(() => _progress = 0.62);
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = context.cs;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          WaterOrb(
            progress: _progress,
            size: 220,
            splash: 1,
            contentBuilder: (_, c, _) => Icon(Icons.water_drop_rounded, size: 56, color: c),
          ).animate().scale(duration: 800.ms, curve: Curves.easeOutBack),
          const SizedBox(height: 36),
          Text(
            'Daily Drip',
            style: context.tt.displayMedium?.copyWith(color: cs.primary),
          ).animate().fadeIn(delay: 300.ms).slideY(begin: 0.3),
          const SizedBox(height: 20),
          Text(
            'Dein persönlicher Begleiter für genug Wasser am Tag – mit smarten Erinnerungen, schönen Statistiken und allen Daten nur auf deinem Handy.',
            textAlign: TextAlign.center,
            style: context.tt.bodyLarge?.copyWith(height: 1.5),
          ).animate().fadeIn(delay: 600.ms).slideY(begin: 0.2),
        ],
      ),
    );
  }
}

class _StepScaffold extends StatelessWidget {
  const _StepScaffold({required this.title, required this.subtitle, required this.children});
  final String title;
  final String subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
      children: [
        Text(title, style: context.tt.headlineMedium).animate().fadeIn().slideX(begin: 0.1),
        const SizedBox(height: 8),
        Text(
          subtitle,
          style: context.tt.bodyLarge?.copyWith(color: context.cs.onSurfaceVariant),
        ).animate().fadeIn(delay: 100.ms),
        const SizedBox(height: 28),
        for (final (i, c) in children.indexed)
          c.animate().fadeIn(delay: (150 + 70 * i).ms).slideY(begin: 0.15, curve: Curves.easeOutCubic),
      ],
    );
  }
}

class _Profile extends StatelessWidget {
  const _Profile({required this.settings, required this.name, required this.onChanged});
  final AppSettings settings;
  final TextEditingController name;
  final ValueChanged<AppSettings> onChanged;

  @override
  Widget build(BuildContext context) {
    final cs = context.cs;
    return _StepScaffold(
      title: 'Erzähl uns von dir',
      subtitle: 'Daraus berechnen wir dein persönliches Tagesziel.',
      children: [
        TextField(
          controller: name,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(
            labelText: 'Dein Name (optional)',
            prefixIcon: const Icon(Icons.person_rounded),
            filled: true,
            fillColor: context.tl.card,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
          ),
        ),
        const SizedBox(height: 20),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const IconBubble(Icons.monitor_weight_rounded),
                  const SizedBox(width: 12),
                  Text('Gewicht', style: context.tt.titleMedium),
                  const Spacer(),
                  Text('${settings.weightKg.round()} kg', style: context.tt.headlineSmall?.copyWith(color: cs.primary)),
                ],
              ),
              Slider(
                value: settings.weightKg.clamp(35, 160),
                min: 35,
                max: 160,
                divisions: 125,
                onChanged: (v) => onChanged(settings.copyWith(weightKg: v.roundToDouble())),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text('Wie aktiv bist du?', style: context.tt.titleMedium),
        const SizedBox(height: 10),
        for (final a in ActivityLevel.values)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _ChoiceCard(
              selected: settings.activity == a,
              icon: switch (a) {
                ActivityLevel.low => Icons.weekend_rounded,
                ActivityLevel.moderate => Icons.directions_walk_rounded,
                ActivityLevel.high => Icons.directions_run_rounded,
              },
              title: a.label,
              subtitle: a.description,
              onTap: () => onChanged(settings.copyWith(activity: a)),
            ),
          ),
        const SizedBox(height: 6),
        Text('Wie ist das Klima bei dir?', style: context.tt.titleMedium),
        const SizedBox(height: 10),
        SegmentedButton<Climate>(
          showSelectedIcon: false,
          segments: [for (final c in Climate.values) ButtonSegment(value: c, label: Text(c.label))],
          selected: {settings.climate},
          onSelectionChanged: (v) => onChanged(settings.copyWith(climate: v.first)),
        ),
      ],
    );
  }
}

class _Rhythm extends StatelessWidget {
  const _Rhythm({required this.settings, required this.onChanged});
  final AppSettings settings;
  final ValueChanged<AppSettings> onChanged;

  Future<void> _pick(BuildContext context, int minutes, void Function(int) set) async {
    final t = await showTimePicker(context: context, initialTime: timeOfDayFromMinutes(minutes));
    if (t != null) set(t.hour * 60 + t.minute);
  }

  @override
  Widget build(BuildContext context) {
    return _StepScaffold(
      title: 'Dein Tagesrhythmus',
      subtitle: 'Erinnerungen kommen nur, wenn du wach bist – und passen sich deinem Fortschritt an.',
      children: [
        Row(
          children: [
            Expanded(
              child: _TimeCard(
                icon: Icons.wb_sunny_rounded,
                label: 'Aufstehen',
                minutes: settings.wakeMinutes,
                onTap: () => _pick(context, settings.wakeMinutes, (m) => onChanged(settings.copyWith(wakeMinutes: m))),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _TimeCard(
                icon: Icons.bedtime_rounded,
                label: 'Schlafen',
                minutes: settings.sleepMinutes,
                onTap: () =>
                    _pick(context, settings.sleepMinutes, (m) => onChanged(settings.copyWith(sleepMinutes: m))),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _ChoiceCard(
          selected: settings.remindersEnabled,
          icon: Icons.notifications_active_rounded,
          title: 'Trinkerinnerungen aktivieren',
          subtitle:
              'Etwa alle ${settings.reminderIntervalMin} Minuten, mit „+ getrunken"-Knopf direkt in der Benachrichtigung.',
          onTap: () => onChanged(settings.copyWith(remindersEnabled: !settings.remindersEnabled)),
          trailing: Switch(
            value: settings.remindersEnabled,
            onChanged: (v) => onChanged(settings.copyWith(remindersEnabled: v)),
          ),
        ),
      ],
    );
  }
}

class _Goal extends StatelessWidget {
  const _Goal({required this.settings, required this.goal, required this.onChanged});
  final AppSettings settings;
  final int goal;
  final ValueChanged<AppSettings> onChanged;

  @override
  Widget build(BuildContext context) {
    final cs = context.cs;
    final glasses = (goal / 250).round();
    return _StepScaffold(
      title: 'Dein Tagesziel',
      subtitle:
          'Berechnet aus ${settings.weightKg.round()} kg, Aktivität „${settings.activity.label}" und Klima „${settings.climate.label}".',
      children: [
        Center(
          child: AnimatedMl(
            goal,
            duration: const Duration(milliseconds: 1400),
            format: (v) => formatMl((v / 10).round() * 10),
            style: context.tt.displayLarge?.copyWith(color: cs.primary),
          ),
        ),
        Center(
          child: Text(
            '≈ $glasses Gläser à 250 ml',
            style: context.tt.titleMedium?.copyWith(color: cs.onSurfaceVariant),
          ),
        ),
        const SizedBox(height: 20),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 6,
          runSpacing: 6,
          children: [
            for (var i = 0; i < glasses; i++)
              Icon(Icons.local_drink_rounded, color: cs.primary.withValues(alpha: 0.75), size: 26)
                  .animate()
                  .fadeIn(delay: (300 + 50 * i).ms)
                  .scale(begin: const Offset(0.3, 0.3), curve: Curves.easeOutBack),
          ],
        ),
        const SizedBox(height: 24),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Anpassen', style: context.tt.titleSmall),
              Slider(
                value: (settings.goalAuto ? goal : settings.manualGoalMl).toDouble().clamp(1000, 5000),
                min: 1000,
                max: 5000,
                divisions: 80,
                onChanged: (v) => onChanged(settings.copyWith(goalAuto: false, manualGoalMl: (v / 50).round() * 50)),
              ),
              if (!settings.goalAuto)
                TextButton.icon(
                  onPressed: () => onChanged(settings.copyWith(goalAuto: true)),
                  icon: const Icon(Icons.auto_awesome_rounded),
                  label: const Text('Empfehlung verwenden'),
                ),
              Text(
                'Richtwert: ca. 35 ml pro kg Körpergewicht, davon ~20 % aus der Nahrung. Kein Ersatz für ärztlichen Rat.',
                style: context.tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ChoiceCard extends StatelessWidget {
  const _ChoiceCard({
    required this.selected,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.trailing,
  });

  final bool selected;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final cs = context.cs;
    return Pressable(
      scale: 0.97,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: selected ? cs.primary.withValues(alpha: context.isDark ? 0.2 : 0.1) : context.tl.card,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: selected ? cs.primary : Colors.transparent, width: 2),
        ),
        child: Row(
          children: [
            IconBubble(icon, filled: selected),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: context.tt.titleSmall),
                  Text(subtitle, style: context.tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                ],
              ),
            ),
            ?trailing,
          ],
        ),
      ),
    );
  }
}

class _TimeCard extends StatelessWidget {
  const _TimeCard({required this.icon, required this.label, required this.minutes, required this.onTap});
  final IconData icon;
  final String label;
  final int minutes;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      child: Column(
        children: [
          IconBubble(icon),
          const SizedBox(height: 10),
          Text(label, style: context.tt.labelLarge?.copyWith(color: context.cs.onSurfaceVariant)),
          Text(formatMinutes(minutes), style: context.tt.headlineSmall),
        ],
      ),
    );
  }
}
