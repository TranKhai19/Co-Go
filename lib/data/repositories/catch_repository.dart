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
  /// Max bonus a throw can add to the catch rate (mirrors the server-side clamp).
  static const double maxCatchBonus = 0.35;

  /// Submit catch attempt either via Supabase RPC catch_co or local fallback.
  ///
  /// [catchBonus] comes from throw quality (Nice/Great/Excellent) and is clamped
  /// to [0, maxCatchBonus] both here and on the server.
  Future<CatchResult> catchCo({
    required ActiveSpawn spawn,
    required double userLat,
    required double userLng,
    double catchBonus = 0.0,
    bool minigameWon = false,
  }) async {
    final client = SupabaseService.client;
    final bonus = catchBonus.clamp(0.0, maxCatchBonus).toDouble();

    if (client != null) {
      final baseParams = {
        'p_spawn_id': spawn.id,
        'p_user_lat': userLat,
        'p_user_lng': userLng,
      };
      try {
        final response = await client.rpc('catch_co', params: {
          ...baseParams,
          'p_catch_bonus': minigameWon ? 0.95 : bonus,
        });
        if (response is Map<String, dynamic>) {
          return CatchResult.fromJson(response);
        }
      } catch (e) {
        debugPrint('[CatchRepository] catch_co RPC error: $e. Using local validation.');
      }
    }

    // Local validation logic
    final userPos = LatLng(userLat, userLng);
    final spawnPos = LatLng(spawn.lat, spawn.lng);
    final distance = GeoUtils.distanceMeters(userPos, spawnPos);

    // Allow graceful 60m radius during the catch encounter to account for GPS drift
    if (distance > 60.0 && !minigameWon) {
      return CatchResult(
        success: false,
        message: 'Quá xa! Bạn cách mục tiêu ${distance.toStringAsFixed(1)} mét.',
      );
    }

    final coName = spawn.coType?.name ?? 'Cò DTU';

    // If player won the interactive struggle minigame, catch is guaranteed!
    if (minigameWon) {
      return CatchResult(
        success: true,
        message: 'Bắt thành công $coName!',
        coName: coName,
        coType: spawn.coTypeId,
      );
    }

    final catchRate = math.min((spawn.coType?.baseCatchRate ?? 0.5) + bonus, 0.98);
    final randomVal = math.Random().nextDouble();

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
