import 'dart:io';
import 'dart:ui';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models/crop_model.dart';
import '../utils/crop_share_text.dart';

class CropShareService {
  CropShareService({
    http.Client Function()? clientFactory,
    Future<Directory> Function()? temporaryDirectory,
    Future<ShareResult> Function(List<XFile>, String, Rect)? shareFiles,
    Future<ShareResult> Function(String, Rect)? shareText,
    this.downloadTimeout = const Duration(seconds: 8),
  }) : _clientFactory = clientFactory ?? http.Client.new,
       _temporaryDirectory = temporaryDirectory ?? getTemporaryDirectory,
       _shareFiles = shareFiles ?? _nativeFiles,
       _shareText = shareText ?? _nativeText;

  final Duration downloadTimeout;
  final http.Client Function() _clientFactory;
  final Future<Directory> Function() _temporaryDirectory;
  final Future<ShareResult> Function(List<XFile>, String, Rect) _shareFiles;
  final Future<ShareResult> Function(String, Rect) _shareText;

  static Future<ShareResult> _nativeFiles(
    List<XFile> files,
    String text,
    Rect origin,
  ) => Share.shareXFiles(files, text: text, sharePositionOrigin: origin);

  static Future<ShareResult> _nativeText(String text, Rect origin) =>
      Share.share(text, sharePositionOrigin: origin);

  /// False means the share sheet could not open, not that a user dismissed it.
  Future<bool> share({
    required CropModel crop,
    required String text,
    required Rect origin,
    bool Function()? isCurrent,
  }) async {
    if (!canShareCrop(crop)) return false;
    Directory? directory;
    XFile? photo;
    try {
      final uri = Uri.tryParse(crop.imageUrl.trim());
      if (uri != null &&
          (uri.scheme == 'https' || uri.scheme == 'http') &&
          uri.host.isNotEmpty &&
          uri.userInfo.isEmpty) {
        // Deliberately unauthenticated: never send session tokens to image hosts.
        final client = _clientFactory();
        try {
          final response = await client.get(uri).timeout(downloadTimeout);
          final mime = response.headers['content-type']
              ?.split(';')
              .first
              .trim()
              .toLowerCase();
          const extensions = {
            'image/jpeg': 'jpg',
            'image/png': 'png',
            'image/webp': 'webp',
            'image/gif': 'gif',
          };
          final extension = extensions[mime];
          if (response.statusCode == 200 &&
              extension != null &&
              response.bodyBytes.isNotEmpty) {
            directory = await (await _temporaryDirectory()).createTemp(
              'crop-share-',
            );
            final file = File('${directory.path}/crop.$extension');
            await file.writeAsBytes(response.bodyBytes, flush: true);
            photo = XFile(file.path, mimeType: mime);
          }
        } catch (_) {
          // Network, timeout and temporary-file errors all use text fallback.
        } finally {
          client.close();
        }
      }
      if (isCurrent != null && !isCurrent()) return false;
      if (photo != null) {
        try {
          await _shareFiles([photo], text, origin);
          return true;
        } catch (_) {
          // Platforms unable to share this image can still share the listing.
        }
      }
      if (isCurrent != null && !isCurrent()) return false;
      await _shareText(text, origin);
      return true;
    } catch (_) {
      return false;
    } finally {
      // Native plugins have copied/consumed the file before resolving the call.
      try {
        await directory?.delete(recursive: true);
      } catch (_) {
        /* Best effort. */
      }
    }
  }
}
