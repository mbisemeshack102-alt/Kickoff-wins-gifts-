import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Private cloud storage for tournament evidence and player documents.
/// Each object is stored under <user-id>/<category>/ so Storage RLS
/// limits access to the authenticated owner.
class TournamentStorageService {
  TournamentStorageService._();

  static const String bucket = 'tournament-files';
  static SupabaseClient get _client => Supabase.instance.client;

  static Future<String> upload({
    required XFile file,
    required String category,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw const AuthException('Ingia kwenye akaunti kabla ya kupakia faili.');
    }

    final safeCategory = category.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '');
    if (safeCategory.isEmpty) {
      throw ArgumentError('Aina ya faili haijakubalika.');
    }

    final extension = file.name.split('.').last.toLowerCase();
    const allowed = {'jpg', 'jpeg', 'png', 'webp', 'pdf', 'mp4'};
    if (!allowed.contains(extension)) {
      throw const FormatException('Aina ya faili hairuhusiwi.');
    }

    final mimeType = switch (extension) {
      'png' => 'image/png',
      'webp' => 'image/webp',
      'pdf' => 'application/pdf',
      'mp4' => 'video/mp4',
      _ => 'image/jpeg',
    };

    final timestamp = DateTime.now().microsecondsSinceEpoch;
    final path = '${user.id}/$safeCategory/$timestamp.$extension';
    await _client.storage.from(bucket).upload(
      path,
      File(file.path),
      fileOptions: FileOptions(contentType: mimeType, upsert: false),
    );
    return path;
  }

  /// Generate a short-lived URL for a private object.
  static Future<String> createDownloadUrl(
    String path, {
    int expiresInSeconds = 3600,
  }) async {
    _requireOwnPath(path);
    return _client.storage.from(bucket).createSignedUrl(
      path,
      expiresInSeconds,
    );
  }

  /// Delete only an object stored in the current user's own folder.
  static Future<void> delete(String path) async {
    _requireOwnPath(path);
    await _client.storage.from(bucket).remove([path]);
  }

  static void _requireOwnPath(String path) {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw const AuthException('Ingia kwenye akaunti kwanza.');
    }
    if (!path.startsWith('${user.id}/')) {
      throw const AuthException('Huna ruhusa ya kufikia faili hili.');
    }
  }
}
