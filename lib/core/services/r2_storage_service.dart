import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:minio/minio.dart';
import '../config/r2_config.dart';

/// Service to handle file uploads and CDN asset retrieval via Cloudflare R2 Object Storage.
class R2StorageService {
  R2StorageService._();
  static final R2StorageService instance = R2StorageService._();

  Minio? _minioClient;

  Minio? get _client {
    if (!R2Config.isConfigured) return null;
    _minioClient ??= Minio(
      endPoint: R2Config.endPoint,
      accessKey: R2Config.accessKeyId,
      secretKey: R2Config.secretAccessKey,
      useSSL: true,
      region: 'auto',
    );
    return _minioClient;
  }

  /// Uploads raw bytes to Cloudflare R2 bucket and returns the public CDN URL.
  Future<String?> uploadBytes({
    required Uint8List bytes,
    required String path,
    String contentType = 'image/jpeg',
  }) async {
    final cleanPath = path.startsWith('/') ? path.substring(1) : path;

    // On Flutter Web, upload through the CORS-safe Next.js / server R2 proxy API
    // to bypass Cloudflare R2 bucket direct-browser CORS restrictions.
    if (kIsWeb) {
      final candidates = <String>[
        '${Uri.base.origin}/api/storage/upload',
        if (Uri.base.host == 'localhost' || Uri.base.host == '127.0.0.1')
          'http://localhost:4000/api/storage/upload',
      ];
      for (final endpoint in candidates) {
        try {
          final request = http.MultipartRequest('POST', Uri.parse(endpoint));
          final filename = cleanPath.split('/').last;
          request.fields['path'] = cleanPath;
          request.fields['contentType'] = contentType;
          request.files.add(
            http.MultipartFile.fromBytes(
              'file',
              bytes,
              filename: filename,
            ),
          );
          final streamed = await request.send().timeout(const Duration(seconds: 20));
          final body = await streamed.stream.bytesToString();
          if (streamed.statusCode >= 200 && streamed.statusCode < 300) {
            final decoded = jsonDecode(body) as Map<String, dynamic>;
            final url = decoded['url']?.toString();
            if (url != null && url.isNotEmpty) {
              debugPrint('[R2StorageService] Web proxy upload succeeded: $url');
              return url;
            }
          }
        } catch (e) {
          debugPrint('[R2StorageService] Web proxy upload failed ($endpoint): $e');
        }
      }
    }

    if (!R2Config.isConfigured || _client == null) {
      debugPrint('[R2StorageService] R2 credentials not configured. Returning data URI for local/remote rendering.');
      final b64 = base64Encode(bytes);
      return 'data:$contentType;base64,$b64';
    }

    try {
      final stream = Stream<Uint8List>.value(bytes);
      await _client!.putObject(
        R2Config.bucketName,
        cleanPath,
        stream,
        size: bytes.length,
        metadata: {'Content-Type': contentType},
      );

      final publicUrl = R2Config.getPublicUrl(cleanPath);
      debugPrint('[R2StorageService] Uploaded successfully to R2: $publicUrl');
      return publicUrl;
    } catch (e) {
      debugPrint('[R2StorageService] Upload error: $e, falling back to data URI');
      final b64 = base64Encode(bytes);
      return 'data:$contentType;base64,$b64';
    }
  }

  /// Uploads user profile avatar to Cloudflare R2: `avatars/<userId>_<timestamp>.<ext>`
  Future<String?> uploadAvatar({
    required Uint8List bytes,
    required String userId,
    String extension = 'jpg',
  }) async {
    final fileName = 'avatars/${userId}_${DateTime.now().millisecondsSinceEpoch}.$extension';
    return uploadBytes(bytes: bytes, path: fileName, contentType: 'image/$extension');
  }

  /// Uploads moments feed photo to Cloudflare R2: `moments/<userId>_<timestamp>.<ext>`
  Future<String?> uploadMomentPhoto({
    required Uint8List bytes,
    required String userId,
    String extension = 'jpg',
  }) async {
    final fileName = 'moments/${userId}_${DateTime.now().millisecondsSinceEpoch}.$extension';
    return uploadBytes(bytes: bytes, path: fileName, contentType: 'image/$extension');
  }

  /// Uploads room cover banner to Cloudflare R2: `rooms/<roomId>_<timestamp>.<ext>`
  Future<String?> uploadRoomCover({
    required Uint8List bytes,
    required String roomId,
    String extension = 'jpg',
  }) async {
    final fileName = 'rooms/${roomId}_${DateTime.now().millisecondsSinceEpoch}.$extension';
    return uploadBytes(bytes: bytes, path: fileName, contentType: 'image/$extension');
  }
}
