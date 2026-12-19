import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../logic/tips.dart';
import '../../theme/app_theme.dart';
import '../common.dart';

/// Hintergrundwissen zum gesunden Trinken.
class KnowledgeScreen extends StatelessWidget {
  const KnowledgeScreen({super.key});

  static const _facts = [
    (
      Icons.straighten_rounded,
      'Wie viel?',
      'Die EFSA empfiehlt pro Tag insgesamt etwa 2,0 L Wasser für Frauen und 2,5 L für Männer. Rund 20 % davon stammen aus der Nahrung – über Getränke bleiben also ca. 1,5–2 L. Faustregel: 30–35 ml pro kg Körpergewicht.',
    ),
    (
      Icons.calculate_rounded,
      'So rechnet Daily Drip',
      '35 ml × Körpergewicht, abzüglich 20 % aus der Nahrung, plus Zuschläge für Aktivität (+350/+700 ml) und Klima (+300/+600 ml). Ergebnis gerundet auf 50 ml, begrenzt auf 1,5–4,5 L.',
    ),
    (
      Icons.timelapse_rounded,
      'Wann?',
      'Über den Tag verteilt, in kleinen Portionen von 200–300 ml. Die Nieren verarbeiten nur etwa 0,8–1 L pro Stunde – sehr große Mengen auf einmal werden größtenteils direkt wieder ausgeschieden.',
    ),
    (
      Icons.fitness_center_rounded,
      'Sport & Hitze',
      'Pro Stunde Sport ca. 0,5–1 L zusätzlich. Bei Hitze steigt der Bedarf ebenfalls deutlich. Nutze dafür die Bonus-Schalter auf der Startseite.',
    ),
    (
      Icons.health_and_safety_rounded,
      'Wichtiger Hinweis',
      'Das sind allgemeine Richtwerte für gesunde Erwachsene und keine medizinische Beratung. Bei Herz- oder Nierenerkrankungen, in der Schwangerschaft oder bei Medikamenten bitte ärztlich abklären, wie viel du trinken solltest.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Richtig trinken')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
        children: [
          for (final (i, f) in _facts.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: AppCard(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    IconBubble(f.$1, filled: true),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(f.$2, style: context.tt.titleMedium),
                          const SizedBox(height: 6),
                          Text(f.$3, style: context.tt.bodyMedium?.copyWith(height: 1.45)),
                        ],
                      ),
                    ),
                  ],
                ),
              ).animate().fadeIn(delay: (60 * i).ms).slideY(begin: 0.08),
            ),
          const SectionTitle('Alle Tipps'),
          for (final t in hydrationTips)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              leading: const Icon(Icons.water_drop_rounded),
              title: Text(t.title, style: context.tt.titleSmall),
              subtitle: Text(t.text),
            ),
        ],
      ),
    );
  }
}
