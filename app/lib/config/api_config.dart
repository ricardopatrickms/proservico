import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_dotenv/flutter_dotenv.dart';

class ApiConfig {
  static String get baseUrl {
    final raw = dotenv.env['API_BASE_URL'] ?? '';
    return _remapLocalhostForAndroid(raw);
  }

  static String get origin =>
      baseUrl.replaceFirst(RegExp(r'/api/?$'), '');

  static String get broadcastAuthUrl => '$baseUrl/broadcasting/auth';

  static String get reverbKey =>
      (dotenv.env['REVERB_APP_KEY'] ?? '').trim();

  static String get reverbHost {
    final raw = (dotenv.env['REVERB_HOST'] ?? '127.0.0.1').trim();
    if (kIsWeb || raw.isEmpty) return raw;
    if (!Platform.isAndroid) return raw;
    if (raw == '127.0.0.1' || raw == 'localhost') return '10.0.2.2';
    return raw;
  }

  static int get reverbPort =>
      int.tryParse((dotenv.env['REVERB_PORT'] ?? '8080').trim()) ?? 8080;

  static String get reverbScheme {
    final raw = (dotenv.env['REVERB_SCHEME'] ?? 'ws').trim().toLowerCase();
    if (raw == 'https') return 'wss';
    if (raw == 'http') return 'ws';
    return raw.isEmpty ? 'ws' : raw;
  }

  /// Monta a URL pública do arquivo a partir do host em `API_BASE_URL`.
  static String resolveStorageUrl(String pathOrUrl) {
    var path = pathOrUrl.contains('://')
        ? Uri.parse(pathOrUrl).path
        : pathOrUrl;
    path = path.replaceFirst(RegExp(r'^/'), '');
    if (!path.startsWith('storage/')) path = 'storage/$path';
    return '$origin/$path';
  }

  static String _remapLocalhostForAndroid(String raw) {
    if (kIsWeb || raw.isEmpty) return raw;
    if (!Platform.isAndroid) return raw;

    // No emulador Android, 127.0.0.1 é o próprio emulador — o PC é 10.0.2.2.
    return raw
        .replaceFirst('://127.0.0.1', '://10.0.2.2')
        .replaceFirst('://localhost', '://10.0.2.2');
  }
}
