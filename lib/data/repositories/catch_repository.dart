import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';
import '../../core/config/app_config.dart';
import '../../core/config/supabase_client.dart';
import '../../core/utils/geo_utils.dart';
import '../models/active_spawn.dart';

class CatchResult {
  final bool success;
  final bool fled;
  final bool isAlreadyCaughtByOther;
  final String message;
  final String? coName;
  final String? coType;

  const CatchResult({
    required this.success,
    this.fled = false,
    this.isAlreadyCaughtByOther = false,
    required this.message,
    this.coName,
    this.coType,
  });

  factory CatchResult.fromJson(Map<String, dynamic> json) {
    return CatchResult(
      success: json['success'] as bool? ?? false,
      fled: json['fled'] as bool? ?? false,
      isAlreadyCaughtByOther: json['is_already_caught'] as bool? ?? false,
      message: json['message'] as String? ?? '',
      coName: json['co_name'] as String?,
      coType: json['co_type'] as String?,
    );
  }
}

class CatchRepository {
  /// Max bonus a throw can add to the catch rate (mirrors the server-side clamp).
  static const double maxCatchBonus = 0.35;

  /// Submit catch attempt and persist to database upon success.
  ///
  /// [catchBonus] comes from throw quality (Nice/Great/Excellent) and is clamped
  /// to [0, maxCatchBonus].
  Future<CatchResult> catchCo({
    required ActiveSpawn spawn,
    required double userLat,
    required double userLng,
    double catchBonus = 0.0,
    bool minigameWon = false,
  }) async {
    final client = SupabaseService.client;
    final bonus = catchBonus.clamp(0.0, maxCatchBonus).toDouble();

    final userPos = LatLng(userLat, userLng);

    // 1. Kiểm tra Geofence: Phải ở trong khuôn viên trường DTU (dung sai tối đa 5m)
    if (!GeoUtils.isWithinDTUCampus(userPos)) {
      return const CatchResult(
        success: false,
        fled: true,
        message: 'Bạn đang ở ngoài khuôn viên trường ĐH Duy Tân! Hãy vào trong trường để bắt Cò.',
      );
    }

    // 2. Kiểm tra cự ly bắt (trong bán kính cho phép)
    final spawnPos = LatLng(spawn.lat, spawn.lng);
    final distance = GeoUtils.distanceMeters(userPos, spawnPos);

    if (distance > AppConfig.maxCatchDistanceMeters && !minigameWon) {
      return CatchResult(
        success: false,
        message: 'Quá xa! Bạn chỉ được bắt Cò trong phạm vi ${AppConfig.maxCatchDistanceMeters.toStringAsFixed(1)}m (hiện cách ${distance.toStringAsFixed(1)}m).',
      );
    }

    final coName = spawn.coType?.name ?? 'Cò DTU';
    bool isSuccess = minigameWon;

    if (!isSuccess) {
      // Công thức tính P_catch từ Bảng cân bằng thông số (Balancing Sheet):
      // P_catch = clamp(P_base × M_distance × M_flick, 0.05, 0.95)
      final pBase = spawn.coType?.baseCatchRate ?? 0.70;

      double mDistance = 1.0;
      if (distance <= 1.0) {
        mDistance = 1.1; // Gần (<= 1.0m)
      } else if (distance <= 2.0) {
        mDistance = 1.0; // Vừa (1.0m - 2.0m)
      } else {
        mDistance = 0.75; // Xa (2.0m - 2.5m)
      }

      double mFlick = 1.0;
      if (bonus >= 0.25) {
        mFlick = 1.2; // Hoàn hảo
      } else if (bonus >= 0.10) {
        mFlick = 1.0; // Tốt
      } else {
        mFlick = 0.8; // Yếu
      }

      final pCatch = (pBase * mDistance * mFlick).clamp(0.05, 0.95);
      final randomVal = math.Random().nextDouble();
      isSuccess = randomVal <= pCatch;
    }

    if (!isSuccess) {
      return CatchResult(
        success: false,
        fled: true,
        message: '$coName đã cảnh giác và tẩu thoát!',
        coName: coName,
        coType: spawn.coTypeId,
      );
    }

    // =========================================================================
    // CƠ CHẾ ĐUA BẮT REALTIME (Ai nhanh tay hơn người đó được)
    // Atomic Claim: Chỉ người gửi lệnh thành công đầu tiên mới bắt được Cò
    // =========================================================================
    if (client != null) {
      final user = client.auth.currentUser;
      if (user != null) {
        bool claimSuccessful = false;
        bool alreadyCaught = false;

        // 1. Thử claim qua RPC 'claim_spawn' trước (nguyên tử tuyệt đối)
        try {
          final dynamic rpcRes = await client.rpc('claim_spawn', params: {
            'p_spawn_id': spawn.id,
            'p_user_lat': userLat,
            'p_user_lng': userLng,
          });

          if (rpcRes is Map) {
            if (rpcRes['is_already_caught'] == true) {
              alreadyCaught = true;
            } else if (rpcRes['success'] == true) {
              claimSuccessful = true;
            }
          }
        } catch (rpcErr) {
          debugPrint('[CatchRepository] claim_spawn RPC chưa sẵn sàng ($rpcErr), chuyển sang atomic query...');
        }

        if (alreadyCaught) {
          return CatchResult(
            success: false,
            fled: true,
            isAlreadyCaughtByOther: true,
            message: 'Bé $coName vừa bị một sinh viên khác nhanh tay bắt mất rồi!',
            coName: coName,
            coType: spawn.coTypeId,
          );
        }

        // 2. Nếu RPC chưa có hoặc không áp dụng, dùng atomic update trực tiếp trên active_spawns:
        if (!claimSuccessful) {
          try {
            final List<dynamic> claimList = await client
                .from('active_spawns')
                .update({
                  'is_active': false,
                  'caught_by': user.id,
                  'caught_at': DateTime.now().toIso8601String(),
                })
                .eq('id', spawn.id)
                .eq('is_active', true)
                .select('id');

            if (claimList.isEmpty) {
              // 0 dòng được update => Người chơi khác đã bắt trước trong tích tắc!
              return CatchResult(
                success: false,
                fled: true,
                isAlreadyCaughtByOther: true,
                message: 'Bé $coName vừa bị một sinh viên khác nhanh tay bắt mất rồi!',
                coName: coName,
                coType: spawn.coTypeId,
              );
            }
            claimSuccessful = true;
          } catch (e) {
            debugPrint('[CatchRepository] Lỗi atomic update active_spawns: $e');
            // Mock / Local mode: Cho phép tiếp tục
            claimSuccessful = true;
          }
        }

        // 3. Sau khi đã giành chiến thắng (claimSuccessful == true):
        // Lưu vào bảng user_catches
        try {
          await client.from('user_catches').insert({
            'user_id': user.id,
            'co_type_id': spawn.coTypeId,
            'spawn_id': spawn.id,
            'lat': userLat,
            'lng': userLng,
            'caught_at': DateTime.now().toIso8601String(),
          });
          debugPrint('[CatchRepository] Đã ghi nhận chiến thắng bắt Cò ${spawn.coTypeId}');
        } catch (_) {}

        // 4. Tăng total_catches trong profiles
        try {
          final profileRes = await client
              .from('profiles')
              .select('total_catches')
              .eq('id', user.id)
              .maybeSingle();

          final currentCatches = (profileRes?['total_catches'] as num?)?.toInt() ?? 0;
          await client.from('profiles').update({
            'total_catches': currentCatches + 1,
            'updated_at': DateTime.now().toIso8601String(),
          }).eq('id', user.id);
        } catch (_) {}

        // 5. Phát broadcast Realtime siêu tốc để máy sinh viên khác lập tức thấy Cò biến mất
        try {
          final broadcastChannel = client.channel('spawns_realtime');
          await broadcastChannel.sendBroadcastMessage(
            event: 'co_caught',
            payload: {
              'spawn_id': spawn.id,
              'catcher_id': user.id,
              'co_name': coName,
            },
          );
        } catch (_) {}
      }
    }

    return CatchResult(
      success: true,
      message: 'Bắt thành công $coName!',
      coName: coName,
      coType: spawn.coTypeId,
    );
  }
}
