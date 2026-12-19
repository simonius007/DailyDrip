import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:home_widget/home_widget.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/format.dart';
import '../../data/models.dart';
import '../../logic/goal_calculator.dart';
import '../../services/backup_service.dart';
import '../../services/notification_service.dart';
import '../../services/update_service.dart';
import '../../services/widget_service.dart';
import '../../state/providers.dart';
import '../../theme/app_theme.dart';
import '../../theme/palettes.dart';
import '../common.dart';
import 'cups_editor.dart';
import 'knowledge_screen.dart';

final appVersionProvider = FutureProvider<String>((ref) async => (await PackageInfo.fromPlatform()).version);

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);
    final recommended = GoalCalculator.recommend(weightKg: s.weightKg, activity: s.activity, climate: s.climate);
    final goal = GoalCalculator.forSettings(s);
    final cs = context.cs;

    Widget section(int i, String title, List<Widget> children) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(title),
        AppCard(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(children: children),
        ),
      ],
    ).animate().fadeIn(delay: (50 * i).ms, duration: 350.ms).slideY(begin: 0.06);

    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        SliverSafeArea(
          bottom: false,
          sliver: SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            sliver: SliverToBoxAdapter(
              child: Text('Einstellungen', style: context.tt.headlineMedium).animate().fadeIn().slideY(begin: -0.2),
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 120),
          sliver: SliverList.list(
            children: [
              // ---------------------------------------------------------- Ziel
              section(0, 'Tagesziel', [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
                  child: Row(
                    children: [
                      AnimatedMl(
                        goal,
                        format: (v) => formatMl(v.round()),
                        style: context.tt.headlineMedium?.copyWith(color: cs.primary),
                      ),
                      const Spacer(),
                      Text(
                        s.goalAuto ? 'automatisch' : 'manuell',
                        style: context.tt.labelLarge?.copyWith(color: cs.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                SwitchListTile(
                  value: s.goalAuto,
                  onChanged: (v) =>
                      notifier.update((x) => x.copyWith(goalAuto: v, manualGoalMl: v ? x.manualGoalMl : recommended)),
                  title: const Text('Automatisch berechnen'),
                  subtitle: Text('Aus Gewicht, Aktivität und Klima · Empfehlung ${formatMl(recommended)}'),
                ),
                AnimatedSize(
                  duration: 300.ms,
                  curve: Curves.easeOutCubic,
                  child: s.goalAuto
                      ? const SizedBox(width: double.infinity)
                      : Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: Slider(
                            value: s.manualGoalMl.toDouble().clamp(1000, 5000),
                            min: 1000,
                            max: 5000,
                            divisions: 80,
                            label: formatMl(s.manualGoalMl),
                            onChanged: (v) => notifier.update((x) => x.copyWith(manualGoalMl: (v / 50).round() * 50)),
                          ),
                        ),
                ),
                ListTile(
                  leading: const Icon(Icons.monitor_weight_rounded),
                  title: const Text('Körpergewicht'),
                  trailing: Text('${s.weightKg.round()} kg', style: context.tt.titleSmall),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Slider(
                    value: s.weightKg.clamp(35, 160),
                    min: 35,
                    max: 160,
                    divisions: 125,
                    label: '${s.weightKg.round()} kg',
                    onChanged: (v) => notifier.update((x) => x.copyWith(weightKg: v.roundToDouble())),
                  ),
                ),
                _EnumRow<ActivityLevel>(
                  icon: Icons.directions_walk_rounded,
                  title: 'Aktivität',
                  values: ActivityLevel.values,
                  selected: s.activity,
                  label: (a) => a.label,
                  onChanged: (a) => notifier.update((x) => x.copyWith(activity: a)),
                ),
                _EnumRow<Climate>(
                  icon: Icons.thermostat_rounded,
                  title: 'Klima',
                  values: Climate.values,
                  selected: s.climate,
                  label: (c) => c.label,
                  onChanged: (c) => notifier.update((x) => x.copyWith(climate: c)),
                ),
                ListTile(
                  leading: const Icon(Icons.add_chart_rounded),
                  title: const Text('Sport-/Hitze-Bonus'),
                  subtitle: const Text('Zuschlag pro aktiviertem Bonus'),
                  trailing: DropdownButton<int>(
                    value: [250, 500, 750, 1000].contains(s.boostMl) ? s.boostMl : 500,
                    underline: const SizedBox.shrink(),
                    borderRadius: BorderRadius.circular(16),
                    items: [
                      for (final v in [250, 500, 750, 1000]) DropdownMenuItem(value: v, child: Text('+${formatMl(v)}')),
                    ],
                    onChanged: (v) => notifier.update((x) => x.copyWith(boostMl: v)),
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.person_rounded),
                  title: const Text('Dein Name'),
                  subtitle: Text(s.name.isEmpty ? 'Für die Begrüßung' : s.name),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _editName(context, ref, s.name),
                ),
              ]),

              // ------------------------------------------------------- Gefäße
              section(1, 'Schnelleingabe', [
                ListTile(
                  leading: const Icon(Icons.local_drink_rounded),
                  title: const Text('Gefäße verwalten'),
                  subtitle: Text(s.cups.map((c) => formatMl(c.ml)).join(' · ')),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CupsEditor())),
                ),
                ListTile(
                  leading: const Icon(Icons.widgets_rounded),
                  title: const Text('Widget zum Startbildschirm'),
                  subtitle: const Text('Wasserkugel mit Tagesstand – größer ziehen für alle Gefäße'),
                  trailing: const Icon(Icons.add_to_home_screen_rounded),
                  onTap: () => _pinWidget(context, ref),
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.vibration_rounded),
                  value: s.haptics,
                  onChanged: (v) => notifier.update((x) => x.copyWith(haptics: v)),
                  title: const Text('Haptisches Feedback'),
                ),
              ]),

              // -------------------------------------------------- Erinnerungen
              section(2, 'Erinnerungen', [
                SwitchListTile(
                  secondary: const Icon(Icons.notifications_active_rounded),
                  value: s.remindersEnabled,
                  onChanged: (v) async {
                    if (v) {
                      final ok = await NotificationService.requestPermission();
                      if (!ok && context.mounted) {
                        showAppSnack(context, 'Benachrichtigungen sind in den Android-Einstellungen deaktiviert.');
                      }
                    }
                    await notifier.update((x) => x.copyWith(remindersEnabled: v));
                  },
                  title: const Text('Trinkerinnerungen'),
                  subtitle: const Text('Mit „+ getrunken"-Knopf direkt in der Benachrichtigung'),
                ),
                AnimatedSize(
                  duration: 350.ms,
                  curve: Curves.easeOutCubic,
                  child: !s.remindersEnabled
                      ? const SizedBox(width: double.infinity)
                      : Column(
                          children: [
                            ListTile(
                              leading: const Icon(Icons.wb_sunny_outlined),
                              title: const Text('Aufstehen'),
                              trailing: Text('${formatMinutes(s.wakeMinutes)} Uhr', style: context.tt.titleSmall),
                              onTap: () => _pickTime(
                                context,
                                s.wakeMinutes,
                                (m) => notifier.update((x) => x.copyWith(wakeMinutes: m)),
                              ),
                            ),
                            ListTile(
                              leading: const Icon(Icons.bedtime_outlined),
                              title: const Text('Schlafengehen'),
                              trailing: Text('${formatMinutes(s.sleepMinutes)} Uhr', style: context.tt.titleSmall),
                              onTap: () => _pickTime(
                                context,
                                s.sleepMinutes,
                                (m) => notifier.update((x) => x.copyWith(sleepMinutes: m)),
                              ),
                            ),
                            ListTile(
                              leading: const Icon(Icons.timer_outlined),
                              title: const Text('Abstand'),
                              trailing: Text(_interval(s.reminderIntervalMin), style: context.tt.titleSmall),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 8),
                              child: Slider(
                                value: s.reminderIntervalMin.toDouble().clamp(30, 240),
                                min: 30,
                                max: 240,
                                divisions: 14,
                                label: _interval(s.reminderIntervalMin),
                                onChanged: (v) => notifier.update((x) => x.copyWith(reminderIntervalMin: v.round())),
                              ),
                            ),
                            SwitchListTile(
                              secondary: const Icon(Icons.auto_awesome_rounded),
                              value: s.smartReminders,
                              onChanged: (v) => notifier.update((x) => x.copyWith(smartReminders: v)),
                              title: const Text('Smarte Erinnerungen'),
                              subtitle: const Text('Öfter, wenn du hinterherhinkst – seltener, wenn du vorne liegst'),
                            ),
                            SwitchListTile(
                              secondary: const Icon(Icons.do_not_disturb_on_outlined),
                              value: s.stopWhenGoalReached,
                              onChanged: (v) => notifier.update((x) => x.copyWith(stopWhenGoalReached: v)),
                              title: const Text('Pause nach erreichtem Ziel'),
                            ),
                            ListTile(
                              leading: const Icon(Icons.send_rounded),
                              title: const Text('Test-Benachrichtigung senden'),
                              onTap: () async {
                                await NotificationService.requestPermission();
                                await NotificationService.showTest(ref.read(waterDataProvider).lastAmountMl);
                              },
                            ),
                          ],
                        ),
                ),
              ]),

              // ---------------------------------------------------- Darstellung
              section(3, 'Darstellung', [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: SegmentedButton<ThemeMode>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(
                        value: ThemeMode.system,
                        icon: Icon(Icons.brightness_auto_rounded),
                        label: Text('System'),
                      ),
                      ButtonSegment(value: ThemeMode.light, icon: Icon(Icons.light_mode_rounded), label: Text('Hell')),
                      ButtonSegment(value: ThemeMode.dark, icon: Icon(Icons.dark_mode_rounded), label: Text('Dunkel')),
                    ],
                    selected: {s.themeMode},
                    onSelectionChanged: (v) => notifier.update((x) => x.copyWith(themeMode: v.first)),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: _PalettePicker(
                    selected: s.paletteId,
                    onSelect: (id) => notifier.update((x) => x.copyWith(paletteId: id)),
                  ),
                ),
              ]),

              // ---------------------------------------------------------- Daten
              section(4, 'Daten & Backup', [
                ListTile(
                  leading: const Icon(Icons.save_alt_rounded),
                  title: const Text('Backup speichern'),
                  subtitle: const Text('Als Datei auf dem Handy, z. B. im Download-Ordner'),
                  onTap: () => _export(context, ref, share: false),
                ),
                ListTile(
                  leading: const Icon(Icons.ios_share_rounded),
                  title: const Text('Backup teilen'),
                  subtitle: const Text('Per Quick Share, Mail, Messenger … aufs neue Handy'),
                  onTap: () => _export(context, ref, share: true),
                ),
                ListTile(
                  leading: const Icon(Icons.restore_page_rounded),
                  title: const Text('Backup importieren'),
                  subtitle: const Text('Daten aus einer Daily-Drip-Datei übernehmen'),
                  onTap: () => _import(context, ref),
                ),
                ListTile(
                  leading: Icon(Icons.delete_forever_rounded, color: cs.error),
                  title: Text('Alle Trinkdaten löschen', style: TextStyle(color: cs.error)),
                  onTap: () => _deleteAll(context, ref),
                ),
              ]),

              // ---------------------------------------------------------- Info
              section(5, 'Wissen', [
                ListTile(
                  leading: const Icon(Icons.menu_book_rounded),
                  title: const Text('Richtig trinken'),
                  subtitle: const Text('Wie viel, wann und warum'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const KnowledgeScreen())),
                ),
              ]),

              // ----------------------------------------------------------- App
              section(6, 'App', [
                const _UpdateTile(),
                ListTile(
                  leading: const Icon(Icons.code_rounded),
                  title: const Text('Daily Drip auf GitHub'),
                  subtitle: const Text('github.com/${UpdateService.repo}'),
                  trailing: const Icon(Icons.open_in_new_rounded),
                  onTap: () => openLink(context, UpdateService.repoUrl),
                ),
              ]),
              const SizedBox(height: 24),
              Center(
                child: Text(
                  'Daily Drip${ref.watch(appVersionProvider).whenOrNull(data: (v) => ' v$v') ?? ''}\n'
                  'Alle Daten bleiben auf deinem Gerät.',
                  textAlign: TextAlign.center,
                  style: context.tt.labelMedium?.copyWith(color: cs.onSurfaceVariant),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _pinWidget(BuildContext context, WidgetRef ref) async {
    await WidgetService.update(ref.read(settingsProvider), ref.read(waterDataProvider));
    final supported = await HomeWidget.isRequestPinWidgetSupported() ?? false;
    if (supported) {
      await HomeWidget.requestPinWidget(qualifiedAndroidName: WidgetService.androidProvider);
    } else if (context.mounted) {
      showAppSnack(context, 'Lange auf den Startbildschirm drücken → Widgets → Daily Drip', icon: Icons.widgets_rounded);
    }
  }

  String _interval(int min) =>
      min % 60 == 0 ? '${min ~/ 60} h' : (min < 60 ? '$min min' : '${min ~/ 60} h ${min % 60} min');

  Future<void> _pickTime(BuildContext context, int minutes, void Function(int) onPicked) async {
    final t = await showTimePicker(context: context, initialTime: timeOfDayFromMinutes(minutes));
    if (t != null) onPicked(t.hour * 60 + t.minute);
  }

  Future<void> _editName(BuildContext context, WidgetRef ref, String current) async {
    final c = TextEditingController(text: current);
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Wie heißt du?'),
        content: TextField(
          controller: c,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(hintText: 'Name (optional)'),
          onSubmitted: (v) => Navigator.pop(ctx, v),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Abbrechen')),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text), child: const Text('Speichern')),
        ],
      ),
    );
    if (name != null) await ref.read(settingsProvider.notifier).update((x) => x.copyWith(name: name.trim()));
  }

  Future<void> _export(BuildContext context, WidgetRef ref, {required bool share}) async {
    final data = ref.read(waterDataProvider);
    final settings = ref.read(settingsProvider);
    final bytes = BackupCodec.encodeBytes(data, settings);
    final name = BackupCodec.fileName(DateTime.now());
    try {
      if (share) {
        await SharePlus.instance.share(
          ShareParams(
            files: [XFile.fromData(bytes, mimeType: 'application/json', name: name)],
            fileNameOverrides: [name],
            subject: 'Daily-Drip-Backup',
            text: 'Mein Daily-Drip-Backup – in der App unter Einstellungen → Backup importieren öffnen.',
          ),
        );
      } else {
        final uri = await FilePicker.saveFile(
          fileName: name,
          bytes: bytes,
          mimeType: 'application/json',
          dialogTitle: 'Backup speichern',
        );
        if (uri != null && context.mounted) {
          showAppSnack(
            context,
            'Backup gespeichert (${data.entries.length} Einträge)',
            icon: Icons.check_circle_rounded,
          );
        }
      }
    } catch (e) {
      if (context.mounted) showAppSnack(context, 'Export fehlgeschlagen: $e', icon: Icons.error_outline_rounded);
    }
  }

  Future<void> _import(BuildContext context, WidgetRef ref) async {
    Backup backup;
    try {
      final file = await FilePicker.pickFile(dialogTitle: 'Backup auswählen');
      if (file == null) return;
      backup = BackupCodec.decode(await file.xFile.readAsString());
    } on BackupException catch (e) {
      if (context.mounted) showAppSnack(context, e.message, icon: Icons.error_outline_rounded);
      return;
    } catch (e) {
      if (context.mounted) {
        showAppSnack(context, 'Datei konnte nicht gelesen werden.', icon: Icons.error_outline_rounded);
      }
      return;
    }
    if (!context.mounted) return;

    final mode = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.restore_page_rounded, size: 36),
        title: const Text('Backup importieren'),
        content: Text(
          '${backup.data.entries.length} Einträge'
          '${backup.exportedAt != null ? ' vom ${backup.exportedAt!.day}.${backup.exportedAt!.month}.${backup.exportedAt!.year}' : ''}.\n\n'
          'Zusammenführen ergänzt fehlende Einträge.\n'
          'Ersetzen löscht alle Daten auf diesem Handy und übernimmt das Backup inkl. Einstellungen.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Abbrechen')),
          TextButton(onPressed: () => Navigator.pop(ctx, 'replace'), child: const Text('Ersetzen')),
          FilledButton(onPressed: () => Navigator.pop(ctx, 'merge'), child: const Text('Zusammenführen')),
        ],
      ),
    );
    if (mode == null) return;
    final replace = mode == 'replace';
    if (replace && backup.settings != null) {
      final keep = ref.read(settingsProvider);
      await ref
          .read(settingsProvider.notifier)
          .replace(
            backup.settings!.copyWith(
              onboardingDone: true,
              unlockedAchievements: {...keep.unlockedAchievements, ...backup.settings!.unlockedAchievements},
            ),
          );
    }
    final added = await ref.read(waterDataProvider.notifier).importData(backup.data, replace: replace);
    if (context.mounted) {
      showAppSnack(
        context,
        replace ? 'Backup übernommen ($added Einträge)' : '$added neue Einträge importiert',
        icon: Icons.check_circle_rounded,
      );
    }
  }

  Future<void> _deleteAll(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: Icon(Icons.warning_amber_rounded, color: ctx.cs.error, size: 36),
        title: const Text('Wirklich alles löschen?'),
        content: const Text(
          'Alle Einträge, Ziele und Boni werden unwiderruflich entfernt. Tipp: Vorher ein Backup speichern.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Abbrechen')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: ctx.cs.error, foregroundColor: ctx.cs.onError),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Löschen'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await ref.read(waterDataProvider.notifier).deleteAll();
      if (context.mounted) showAppSnack(context, 'Alle Trinkdaten gelöscht.');
    }
  }
}

class _EnumRow<T> extends StatelessWidget {
  const _EnumRow({
    required this.icon,
    required this.title,
    required this.values,
    required this.selected,
    required this.label,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final List<T> values;
  final T selected;
  final String Function(T) label;
  final void Function(T) onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: context.cs.primary),
              const SizedBox(width: 16),
              Text(title, style: context.tt.bodyLarge),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<T>(
              showSelectedIcon: false,
              segments: [for (final v in values) ButtonSegment(value: v, label: Text(label(v)))],
              selected: {selected},
              onSelectionChanged: (s) => onChanged(s.first),
            ),
          ),
        ],
      ),
    );
  }
}

class _PalettePicker extends StatelessWidget {
  const _PalettePicker({required this.selected, required this.onSelect});
  final String selected;
  final void Function(String id) onSelect;

  @override
  Widget build(BuildContext context) {
    const items = Palette.all;
    return Wrap(
      spacing: 12,
      runSpacing: 14,
      children: [
        for (final p in items)
          Pressable(
            onTap: () => onSelect(p.id),
            child: SizedBox(
              width: 64,
              child: Column(
                children: [
                  AnimatedContainer(
                    duration: 300.ms,
                    curve: Curves.easeOutCubic,
                    width: 56,
                    height: 56,
                    padding: EdgeInsets.all(selected == p.id ? 4 : 0),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: selected == p.id ? context.cs.onSurface : Colors.transparent,
                        width: 2.5,
                      ),
                    ),
                    child: Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: SweepGradient(colors: [p.waterLight.$1, p.waterLight.$2, p.bgDark, p.waterLight.$1]),
                      ),
                      child: selected == p.id
                          ? const Icon(
                              Icons.check_rounded,
                              color: Colors.white,
                            ).animate().scale(curve: Curves.easeOutBack)
                          : null,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(p.name, style: context.tt.labelSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

Future<void> openLink(BuildContext context, String url) async {
  final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  if (!ok && context.mounted) showAppSnack(context, 'Link konnte nicht geöffnet werden', icon: Icons.link_off_rounded);
}

/// Zeigt den Update-Stand und lädt eine neue Version per Tipp herunter.
class _UpdateTile extends ConsumerWidget {
  const _UpdateTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = context.cs;
    final update = ref.watch(updateProvider);
    final status = update.value;
    final available = status?.available ?? false;

    final (IconData icon, String title, String subtitle) = switch (update) {
      _ when update.isLoading => (Icons.sync_rounded, 'Suche nach Updates …', 'Frage GitHub nach der neuesten Version'),
      AsyncError(:final error) => (Icons.cloud_off_rounded, 'Update-Prüfung fehlgeschlagen', '$error · Tippen zum Wiederholen'),
      _ when available => (
        Icons.system_update_rounded,
        'Update auf v${status!.latest!.version}',
        status.latest!.apkUrl != null ? 'Tippen zum Herunterladen' : 'Tippen, um das Release zu öffnen',
      ),
      _ => (Icons.verified_rounded, 'Daily Drip ist aktuell', 'v${status?.current ?? ''} · Tippen zum erneuten Prüfen'),
    };

    return ListTile(
      leading: update.isLoading
          ? const SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 2.5))
          : Icon(icon, color: available ? cs.primary : null),
      title: Text(title, style: available ? TextStyle(color: cs.primary, fontWeight: FontWeight.w800) : null),
      subtitle: Text(subtitle),
      trailing: available ? Icon(Icons.download_rounded, color: cs.primary) : null,
      onTap: update.isLoading
          ? null
          : () {
              if (available) {
                final latest = status!.latest!;
                openLink(context, latest.apkUrl ?? latest.pageUrl);
                if (latest.apkUrl != null) {
                  showAppSnack(
                    context,
                    'Download läuft im Browser – danach die APK öffnen, deine Daten bleiben erhalten.',
                    icon: Icons.download_rounded,
                  );
                }
              } else {
                ref.invalidate(updateProvider);
              }
            },
    );
  }
}
