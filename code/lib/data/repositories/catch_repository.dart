import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/config/app_config.dart';
import '../../core/config/supabase_client.dart';
import '../../core/utils/geo_utils.dart';
import '../models/active_spawn.dart';
import '../models/catch_record.dart';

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
    final spawnPos = LatLng(spawn.lat, spawn.lng);
    final distance = GeoUtils.distanceMeters(userPos, spawnPos);

    // 1. Kiểm tra Geofence: Phải ở trong khuôn viên trường DTU (dung sai tối đa 5m)
    if (!GeoUtils.isWithinDTUCampus(userPos)) {
      return const CatchResult(
        success: false,
        fled: true,
        message: 'Bạn đang ở ngoài khuôn viên trường ĐH Duy Tân! Hãy vào trong trường để bắt Cò.',
      );
    }

    // 2. Kiểm tra đồng nhất cơ sở: Người chơi ở cơ sở nào chỉ bắt Cò cơ sở đó
    final userCampus = GeoUtils.getNearestCampus(userPos);
    final spawnCampus = GeoUtils.getNearestCampus(spawnPos);
    if (userCampus.id != spawnCampus.id) {
      return CatchResult(
        success: false,
        fled: true,
        message: 'Bạn đang ở ${userCampus.name}, không thể bắt Cò tại ${spawnCampus.name} (cách ${GeoUtils.formatDistance(distance)})!',
      );
    }

    // 3. Kiểm tra cự ly bắt nghiêm ngặt: Phải trong phạm vi bắt (≤ 2.0m)
    if (distance > AppConfig.maxCatchDistanceMeters) {
      return CatchResult(
        success: false,
        message: 'Quá xa! Bạn chỉ được bắt Cò trong phạm vi ${AppConfig.maxCatchDistanceMeters.toStringAsFixed(0)}m (hiện cách ${distance.toStringAsFixed(1)}m).',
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
        bool claimedViaRpc = false;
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
              claimedViaRpc = true;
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
        // Lưu vào bảng user_catches (chỉ khi chưa được RPC claim_spawn ghi nhận để tránh ghi trùng)
        if (!claimedViaRpc) {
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
        }

        // Lưu vào SharedPreferences local history của người dùng
        try {
          final prefs = await SharedPreferences.getInstance();
          final key = 'user_catch_history_${user.id}';
          final localList = prefs.getStringList(key) ?? [];
          final newRecord = jsonEncode({
            'id': 'rec-${DateTime.now().millisecondsSinceEpoch}',
            'co_type_id': spawn.coTypeId,
            'co_name': coName,
            'sprite_asset': spawn.coType?.spriteAsset ?? 'assets/images/mascot/co_mascot.png',
            'rarity': spawn.coType?.rarity ?? 'common',
            'caught_at': DateTime.now().toIso8601String(),
            'lat': userLat,
            'lng': userLng,
            'campus_name': userLat > 16.06 ? 'Cơ sở 03 Quang Trung' : 'Cơ sở 120 Hoàng Minh Thảo',
            'exp': spawn.coType?.exp ?? 10,
          });
          localList.insert(0, newRecord);
          await prefs.setStringList(key, localList);
        } catch (_) {}

        // 4. Tăng total_catches trong profiles (chỉ khi RPC chưa tự cộng)
        if (!claimedViaRpc) {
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
        }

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

  /// Lấy danh sách lịch sử bắt Cò của người dùng
  Future<List<CatchRecord>> fetchCatchHistory({String? userId}) async {
    final client = SupabaseService.client;
    final currentUid = userId ?? client?.auth.currentUser?.id;
    final history = <CatchRecord>[];

    // 1. Đọc từ local cache SharedPreferences trước
    if (currentUid != null) {
      try {
        final prefs = await SharedPreferences.getInstance();
        final rawList = prefs.getStringList('user_catch_history_$currentUid') ?? [];
        for (final item in rawList) {
          final decoded = jsonDecode(item) as Map<String, dynamic>;
          history.add(CatchRecord.fromJson(decoded));
        }
      } catch (e) {
        debugPrint('[CatchRepository] Lỗi đọc local catch history: $e');
      }
    }

    // 2. Nếu có kết nối Supabase, truy vấn bảng user_catches
    if (client != null && currentUid != null) {
      try {
        final res = await client
            .from('user_catches')
            .select('id, co_type_id, caught_at, lat, lng')
            .eq('user_id', currentUid)
            .order('caught_at', ascending: false)
            .limit(50);

        if (res.isNotEmpty) {
          final dbRecords = <CatchRecord>[];
          for (final row in res) {
            final typeId = row['co_type_id']?.toString() ?? 'co_tan_sinh_vien';
            final lat = (row['lat'] as num?)?.toDouble() ?? 16.0746;
            final lng = (row['lng'] as num?)?.toDouble() ?? 108.2228;
            final caughtAt = row['caught_at'] != null
                ? DateTime.tryParse(row['caught_at'] as String) ?? DateTime.now()
                : DateTime.now();

            String name = 'Cò Tân Sinh Viên';
            String sprite = 'assets/images/co/co_tan_sinh_vien.png';
            String rarity = 'common';
            int exp = 10;

            if (typeId.contains('diem_danh')) {
              name = 'Cò Điểm Danh Hộ';
              sprite = 'assets/images/co/co_diem_danh_ho.png';
              rarity = 'rare';
              exp = 20;
            } else if (typeId.contains('chay_diem')) {
              name = 'Cò Chạy Điểm';
              sprite = 'assets/images/co/co_chay_diem.png';
              rarity = 'very_rare';
              exp = 35;
            } else if (typeId.contains('thi_ho')) {
              name = 'Cò Thi Hộ';
              sprite = 'assets/images/co/co_thi_ho.png';
              rarity = 'boss';
              exp = 60;
            }

            dbRecords.add(
              CatchRecord(
                id: row['id']?.toString() ?? '',
                coTypeId: typeId,
                coName: name,
                spriteAsset: sprite,
                rarity: rarity,
                caughtAt: caughtAt,
                lat: lat,
                lng: lng,
                campusName: lat > 16.06 ? 'Cơ sở 03 Quang Trung' : 'Cơ sở 120 Hoàng Minh Thảo',
                exp: exp,
              ),
            );
          }

          if (dbRecords.isNotEmpty) {
            return dbRecords;
          }
        }
      } catch (e) {
        debugPrint('[CatchRepository] Supabase fetch user_catches: $e');
      }
    }

    if (history.isNotEmpty) {
      return history;
    }

    // 3. Fallback: Bản ghi mẫu lịch sử bắt Cò ban đầu nếu người dùng mới tham gia
    return _generateDefaultCatchHistory();
  }

  List<CatchRecord> _generateDefaultCatchHistory() {
    final now = DateTime.now();
    return [
      CatchRecord(
        id: 'mock-hist-1',
        coTypeId: 'co_tan_sinh_vien',
        coName: 'Cò Tân Sinh Viên',
        spriteAsset: 'assets/images/co/co_tan_sinh_vien.png',
        rarity: 'common',
        caughtAt: now.subtract(const Duration(hours: 1, minutes: 15)),
        lat: 16.0746,
        lng: 108.2228,
        campusName: 'Cơ sở 03 Quang Trung (Khuôn viên chính)',
        exp: 10,
      ),
      CatchRecord(
        id: 'mock-hist-2',
        coTypeId: 'co_diem_danh_ho',
        coName: 'Cò Điểm Danh Hộ',
        spriteAsset: 'assets/images/co/co_diem_danh_ho.png',
        rarity: 'rare',
        caughtAt: now.subtract(const Duration(hours: 4, minutes: 40)),
        lat: 16.0492,
        lng: 108.1601,
        campusName: 'Cơ sở 120 Hoàng Minh Thảo (Giảng đường B)',
        exp: 20,
      ),
      CatchRecord(
        id: 'mock-hist-3',
        coTypeId: 'co_tan_sinh_vien',
        coName: 'Cò Tân Sinh Viên',
        spriteAsset: 'assets/images/co/co_tan_sinh_vien.png',
        rarity: 'common',
        caughtAt: now.subtract(const Duration(days: 1, hours: 2)),
        lat: 16.0748,
        lng: 108.2230,
        campusName: 'Cơ sở 03 Quang Trung (Căn-tin tầng 1)',
        exp: 10,
      ),
      CatchRecord(
        id: 'mock-hist-4',
        coTypeId: 'co_chay_diem',
        coName: 'Cò Chạy Điểm',
        spriteAsset: 'assets/images/co/co_chay_diem.png',
        rarity: 'very_rare',
        caughtAt: now.subtract(const Duration(days: 2, hours: 5)),
        lat: 16.0495,
        lng: 108.1605,
        campusName: 'Cơ sở 120 Hoàng Minh Thảo (Sân thể thao)',
        exp: 35,
      ),
    ];
  }
}
