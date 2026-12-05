import 'package:flutter/foundation.dart';

/// Resolves Admin / Backend API endpoints across Flutter Web, Android emulator,
/// physical devices (via `--dart-define=ADMIN_API_BASE_URL=...`), and localhost dev.
class ApiConfig {
  ApiConfig._();

  static const String adminApiBaseUrl = String.fromEnvironment(
    'ADMIN_API_BASE_URL',
    defaultValue: '',
  );

  static List<Uri> resolveApiEndpoints(String apiPath, {String query = ''}) {
    final normalizedPath = apiPath.startsWith('/') ? apiPath : '/$apiPath';
    final cleanQuery = query.startsWith('?') ? query.substring(1) : query;
    final pathWithQuery =
        cleanQuery.isEmpty ? normalizedPath : '$normalizedPath?$cleanQuery';

    final endpoints = <Uri>[];
    void addUnique(Uri uri) {
      if (!endpoints.contains(uri)) {
        endpoints.add(uri);
      }
    }

    if (adminApiBaseUrl.isNotEmpty) {
      final base = adminApiBaseUrl.replaceAll(RegExp(r'/+$'), '');
      addUnique(Uri.parse('$base$pathWithQuery'));
    }

    if (kIsWeb) {
      addUnique(Uri.base.resolve(pathWithQuery));
      if ((Uri.base.host == 'localhost' || Uri.base.host == '127.0.0.1') &&
          Uri.base.port != 4000) {
        addUnique(Uri.parse('http://localhost:4000$pathWithQuery'));
      }
    } else {
      addUnique(Uri.parse('http://10.0.2.2:4000$pathWithQuery'));
      addUnique(Uri.parse('http://localhost:4000$pathWithQuery'));
    }

    return endpoints;
  }
}
