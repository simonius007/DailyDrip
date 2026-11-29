class HydrationTip {
  const HydrationTip(this.title, this.text);
  final String title;
  final String text;
}

const hydrationTips = <HydrationTip>[
  HydrationTip(
    'Starte mit einem Glas',
    'Nach der Nacht fehlt dem Körper Flüssigkeit. Ein Glas Wasser direkt nach dem Aufstehen bringt den Kreislauf in Schwung.',
  ),
  HydrationTip(
    'Lieber oft als viel',
    'Die Nieren verarbeiten nur etwa 0,8–1 Liter pro Stunde. Kleine Mengen über den Tag verteilt nutzt der Körper besser als große auf einmal.',
  ),
  HydrationTip(
    'Nicht auf Durst warten',
    'Durst ist ein spätes Signal – wenn er sich meldet, fehlt schon etwas. Regelmäßig trinken beugt Konzentrationstiefs vor.',
  ),
  HydrationTip(
    'Farbe als Kompass',
    'Hellgelber Urin zeigt: alles im Lot. Ist er dunkelgelb, solltest du mehr trinken.',
  ),
  HydrationTip(
    'Sport braucht Extra',
    'Pro Stunde Sport kommen etwa 0,5–1 Liter dazu. Am besten schon vorher und zwischendurch trinken.',
  ),
  HydrationTip(
    'Hitze im Blick',
    'An heißen Tagen verlierst du deutlich mehr Wasser über die Haut. Aktiviere den Hitze-Bonus für ein höheres Tagesziel.',
  ),
  HydrationTip(
    'Abends etwas weniger',
    'In den letzten 1–2 Stunden vor dem Schlafen weniger trinken – so bleibt die Nachtruhe ungestört.',
  ),
  HydrationTip('Wasser griffbereit', 'Eine gefüllte Flasche in Sichtweite erinnert ganz nebenbei ans Trinken.'),
  HydrationTip(
    'Zu jeder Mahlzeit',
    'Gewöhn dir an, zu jeder Mahlzeit ein Glas Wasser zu trinken – ein einfacher Anker im Alltag.',
  ),
  HydrationTip(
    'Essen zählt mit',
    'Etwa 20 % deines Wasserbedarfs deckst du über Nahrung – Gurke, Melone und Suppen sind echte Wasserlieferanten.',
  ),
  HydrationTip(
    'Kaffee ist okay',
    'Kaffee und Tee in normalen Mengen tragen zur Flüssigkeitsbilanz bei – reines Wasser bleibt aber die beste Basis.',
  ),
  HydrationTip('Geschmack ohne Zucker', 'Zitrone, Minze, Gurke oder Beeren geben Wasser Geschmack – ganz ohne Zucker.'),
];

HydrationTip tipOfTheDay(DateTime day) {
  final dayOfYear = day.difference(DateTime(day.year)).inDays;
  return hydrationTips[dayOfYear % hydrationTips.length];
}
