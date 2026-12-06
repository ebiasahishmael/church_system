import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show compute;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../utils/transfer_flyer_compressor.dart';
import 'r2_media_service.dart';

class TransferFlyerService {
  TransferFlyerService._();
  static final _client = Supabase.instance.client;

  static Future<String?> loadReference({String? branchId}) async {
    final result = await _client
        .rpc(
          branchId == null ? 'get_my_transfer_flyer' : 'manage_transfer_flyer',
          params: branchId == null ? null : {'p_branch_id': branchId},
        )
        .timeout(const Duration(seconds: 20));
    return (result as Map)['image_path'] as String?;
  }

  static Future<String?> loadMyUrl() async {
    final userId = _client.auth.currentUser?.id;
    final reference = await loadReference();
    if (userId != _client.auth.currentUser?.id) return null;
    return reference == null
        ? null
        : R2MediaService.resolveImagePath(reference);
  }

  static Future<String> upload(Uint8List source, String branchId) async {
    final bytes = await compute(compressTransferFlyer, source);
    final response = await _client.functions.invoke(
      'r2-media',
      body: {
        'action': 'upload',
        'kind': 'transfer',
        'branch_id': branchId,
        'base64': base64Encode(bytes),
      },
    );
    final reference = (response.data as Map)['image_path'];
    if (reference is! String || !reference.startsWith('r2:')) {
      throw StateError('Could not upload this flyer.');
    }
    return reference;
  }

  static Future<void> save(
    String branchId,
    String? reference,
    String? previous,
  ) async {
    await _client
        .rpc(
          'manage_transfer_flyer',
          params: {
            'p_branch_id': branchId,
            'p_action': reference == null ? 'remove' : 'save',
            'p_image_path': reference,
            'p_expected_path': previous,
          },
        )
        .timeout(const Duration(seconds: 20));
    // Existing scheduled cleanup also retries automatically.
    await R2MediaService.cleanupUnusedImages();
  }
}
