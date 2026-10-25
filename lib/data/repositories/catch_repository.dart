import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';
import '../../core/config/supabase_client.dart';
import '../../core/utils/geo_utils.dart';
import '../models/active_spawn.dart';

class CatchResult {
  final bool success;
  final bool fled;
  final String message;
  final String? coName;
  final String? coType;

  const CatchResult({
    required this.success,
    this.fled = false,
    required this.message,
    this.coName,
    this.coType,
  });

  factory CatchResult.fromJson(Map<String, dynamic> json) {
    return CatchResult(
      success: json['success'] as bool? ?? false,
      fled: json['fled'] as bool? ?? false,
      message: json['message'] as String? ?? '',
      coName: json['co_name'] as String?,
      coType: json['co_type'] as String?,
    );
  }
}

class CatchRepository {
  /// Submit catch attempt either via Supabase RPC catch_co or local fallback
  Future<CatchResult> catchCo({
    required ActiveSpawn spawn,
    required double userLat,
    required double userLng,
  }) async {
    final client = SupabaseService.client;

    if (client != null) {
      try {
        final response = await client.rpc('catch_co', params: {
          'p_spawn_id': spawn.id,
          'p_user_lat': userLat,
          'p_user_lng': userLng,
        });

        if (response is Map<String, dynamic>) {
          return CatchResult.fromJson(response);
        }
      } catch (e) {
        debugPrint('[CatchRepository] Supabase catch_co RPC error: $e. Using local validation.');
      }
    }

    // Local validation logic (matching catch_co SQL implementation)
    final userPos = LatLng(userLat, userLng);
    final spawnPos = LatLng(spawn.lat, spawn.lng);
    final distance = GeoUtils.distanceMeters(userPos, spawnPos);

    if (distance > 30.0) {
      return CatchResult(
        success: false,
        message: 'Quá xa! Bạn cách mục tiêu ${distance.toStringAsFixed(1)} mét (tối đa 30m).',
      );
    }

    final catchRate = spawn.coType?.baseCatchRate ?? 0.5;
    final randomVal = math.Random().nextDouble();
    final coName = spawn.coType?.name ?? 'Cò DTU';

    if (randomVal <= catchRate) {
      return CatchResult(
        success: true,
        message: 'Bắt thành công $coName!',
        coName: coName,
        coType: spawn.coTypeId,
      );
    } else {
      return CatchResult(
        success: false,
        fled: true,
        message: '$coName đã cảnh giác và tẩu thoát!',
        coName: coName,
        coType: spawn.coTypeId,
      );
    }
  }
}
