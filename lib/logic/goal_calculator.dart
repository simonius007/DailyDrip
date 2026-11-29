import '../data/models.dart';

/// Berechnet ein empfohlenes Trink-Tagesziel.
///
/// Grundlage: ca. 35 ml Wasser pro kg Körpergewicht insgesamt, davon kommen
/// rund 20 % über die Nahrung → ≈ 28 ml/kg als Getränke. Dazu Zuschläge für
/// Aktivität und Klima. Ergebnis wird auf 50 ml gerundet und begrenzt.
class GoalCalculator {
  static const mlPerKgTotal = 35.0;
  static const foodShare = 0.2;
  static const minGoal = 1500;
  static const maxGoal = 4500;

  static int recommend({required double weightKg, required ActivityLevel activity, required Climate climate}) {
    final base = weightKg * mlPerKgTotal * (1 - foodShare);
    final raw = base + activity.extraMl + climate.extraMl;
    final rounded = (raw / 50).round() * 50;
    return rounded.clamp(minGoal, maxGoal);
  }

  static int forSettings(AppSettings s) =>
      s.goalAuto ? recommend(weightKg: s.weightKg, activity: s.activity, climate: s.climate) : s.manualGoalMl;
}
