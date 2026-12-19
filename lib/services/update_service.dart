import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// Neueste Version auf GitHub.
class UpdateInfo {
  const UpdateInfo({required this.version, required this.pageUrl, this.apkUrl, this.notes = ''});

  final String version;
  final String pageUrl;

  /// Direkter Download der APK (falls am Release angehängt).
  final String? apkUrl;
  final String notes;
}

/// Ergebnis einer Update-Prüfung.
class UpdateStatus {
  const UpdateStatus({required this.current, this.latest});
  final String current;
  final UpdateInfo? latest;

  bool get available => latest != null && UpdateService.isNewer(latest!.version, current);
}

/// Fragt die GitHub-Releases ab. Es wird nur die öffentliche Release-Liste
/// gelesen – keine Trinkdaten verlassen das Gerät.
class UpdateService {
  static const repo = 'simonius007/DailyDrip';
  static const repoUrl = 'https://github.com/$repo';
  static const releasesUrl = '$repoUrl/releases';

  static Future<UpdateInfo> latest() async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final req = await client.getUrl(Uri.parse('https://api.github.com/repos/$repo/releases/latest'));
      req.headers
        ..set(HttpHeaders.acceptHeader, 'application/vnd.github+json')
        ..set(HttpHeaders.userAgentHeader, 'DailyDrip-App');
      final res = await req.close().timeout(const Duration(seconds: 10));
      final body = await res.transform(utf8.decoder).join();
      if (res.statusCode == 404) throw const UpdateException('Kein öffentliches Release gefunden');
      if (res.statusCode != 200) throw UpdateException('GitHub antwortet mit ${res.statusCode}');
      final j = jsonDecode(body) as Map<String, Object?>;
      final assets = (j['assets'] as List? ?? const []).whereType<Map>().toList();
      String? apk;
      for (final pref in ['arm64-v8a', '.apk']) {
        for (final a in assets) {
          final name = '${a['name']}';
          if (name.endsWith('.apk') && name.contains(pref)) {
            apk ??= a['browser_download_url'] as String?;
          }
        }
      }
      return UpdateInfo(
        version: normalize('${j['tag_name'] ?? ''}'),
        pageUrl: (j['html_url'] as String?) ?? releasesUrl,
        apkUrl: apk,
        notes: (j['body'] as String?)?.trim() ?? '',
      );
    } on SocketException {
      throw const UpdateException('Keine Internetverbindung');
    } on HandshakeException {
      throw const UpdateException('Keine sichere Verbindung möglich');
    } finally {
      client.close(force: true);
    }
  }

  /// "v0.2.1" → "0.2.1", "0.2.1+3" → "0.2.1"
  static String normalize(String v) => v.trim().replaceFirst(RegExp('^[vV]'), '').split('+').first;

  static bool isNewer(String candidate, String current) {
    List<int> parts(String v) => normalize(v).split('.').map((p) => int.tryParse(p) ?? 0).toList();
    final a = parts(candidate), b = parts(current);
    for (var i = 0; i < 3; i++) {
      final x = i < a.length ? a[i] : 0, y = i < b.length ? b[i] : 0;
      if (x != y) return x > y;
    }
    return false;
  }
}

class UpdateException implements Exception {
  const UpdateException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Einmal pro App-Start prüfen; mit `ref.invalidate` erneut.
final updateProvider = FutureProvider<UpdateStatus>((ref) async {
  final current = (await PackageInfo.fromPlatform()).version;
  final latest = await UpdateService.latest();
  return UpdateStatus(current: current, latest: latest);
}, retry: (_, _) => null); // kein automatisches Wiederholen – der Nutzer tippt selbst
