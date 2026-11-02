import 'package:flutter/foundation.dart';
import '../../core/config/supabase_client.dart';
import '../models/leaderboard_entry.dart';

class LeaderboardRepository {
  /// Fetch all-time leaderboard of DTU stork hunters
  Future<List<LeaderboardEntry>> fetchLeaderboard({String? currentUserId}) async {
    final client = SupabaseService.client;

    if (client != null) {
      // 1. Thử gọi RPC 'get_leaderboard'
      try {
        final dynamic res = await client.rpc('get_leaderboard');
        if (res is List && res.isNotEmpty) {
          final entries = <LeaderboardEntry>[];
          for (int i = 0; i < res.length; i++) {
            final row = res[i] as Map<String, dynamic>;
            entries.add(
              LeaderboardEntry.fromJson(
                row,
                rank: i + 1,
                currentUserId: currentUserId,
              ),
            );
          }
          debugPrint('[LeaderboardRepo] Đã tải ${entries.length} người chơi qua RPC get_leaderboard');
          return entries;
        }
      } catch (rpcErr) {
        debugPrint('[LeaderboardRepo] RPC get_leaderboard không khả dụng ($rpcErr), truy vấn trực tiếp bảng profiles...');
      }

      // 2. Fallback: Truy vấn trực tiếp bảng profiles
      try {
        final profilesRes = await client
            .from('profiles')
            .select('id, full_name, student_id, total_catches, role, avatar_url, created_at')
            .order('total_catches', ascending: false)
            .limit(100);

        if (profilesRes.isNotEmpty) {
          final entries = <LeaderboardEntry>[];
          for (int i = 0; i < profilesRes.length; i++) {
            final row = profilesRes[i];
            final catches = (row['total_catches'] as num?)?.toInt() ?? 0;
            // Ước tính số voucher mở khóa (mỗi 3 con Cò ~ 1 voucher)
            final estVouchers = (catches / 3).floor();
            entries.add(
              LeaderboardEntry.fromJson(
                {
                  ...row,
                  'vouchers_unlocked': estVouchers,
                },
                rank: i + 1,
                currentUserId: currentUserId,
              ),
            );
          }
          return entries;
        }
      } catch (tableErr) {
        debugPrint('[LeaderboardRepo] Lỗi truy vấn bảng profiles: $tableErr');
      }
    }

    // 3. Fallback: Danh sách sinh viên tiêu biểu DTU (Offline/Mock mode)
    return _generateMockLeaderboard(currentUserId: currentUserId);
  }

  List<LeaderboardEntry> _generateMockLeaderboard({String? currentUserId}) {
    final mockData = [
      {
        'id': 'dtu-top-1',
        'full_name': 'Trần Duy Khải (Quản Trị Viên)',
        'student_id': 'ADMIN-DTU-01',
        'total_catches': 48,
        'vouchers_unlocked': 6,
        'role': 'admin',
      },
      {
        'id': 'dtu-top-2',
        'full_name': 'Lê Hoàng Minh (K27 CNTT)',
        'student_id': '27211234981',
        'total_catches': 32,
        'vouchers_unlocked': 5,
        'role': 'user',
      },
      {
        'id': 'dtu-top-3',
        'full_name': 'Nguyễn Phương Thảo (K28 Du Lịch)',
        'student_id': '28211098234',
        'total_catches': 24,
        'vouchers_unlocked': 4,
        'role': 'user',
      },
      {
        'id': 'dtu-top-4',
        'full_name': 'Đặng Quốc Huy (K27 Y Dược)',
        'student_id': '27211345129',
        'total_catches': 18,
        'vouchers_unlocked': 3,
        'role': 'user',
      },
      {
        'id': 'dtu-top-5',
        'full_name': 'Võ Thị Mai Lan (K29 Ngoại Ngữ)',
        'student_id': '29211012378',
        'total_catches': 15,
        'vouchers_unlocked': 3,
        'role': 'user',
      },
      {
        'id': 'dtu-top-6',
        'full_name': 'Phạm Hải Đăng (K28 Kinh Tế)',
        'student_id': '28211567890',
        'total_catches': 11,
        'vouchers_unlocked': 2,
        'role': 'user',
      },
      {
        'id': 'dtu-top-7',
        'full_name': 'Hoàng Minh Tuấn (K28 Xây Dựng)',
        'student_id': '28211789012',
        'total_catches': 8,
        'vouchers_unlocked': 2,
        'role': 'user',
      },
      {
        'id': 'dtu-top-8',
        'full_name': 'Nguyễn Văn Tân (K28 CNTT)',
        'student_id': '27211234567',
        'total_catches': 4,
        'vouchers_unlocked': 1,
        'role': 'user',
      },
      {
        'id': 'dtu-top-9',
        'full_name': 'Bùi Thanh Hằng (K29 Quản Trị)',
        'student_id': '29211456789',
        'total_catches': 2,
        'vouchers_unlocked': 0,
        'role': 'user',
      },
    ];

    return List.generate(mockData.length, (i) {
      final item = mockData[i];
      final isCurrent = currentUserId != null && item['id'] == currentUserId;
      return LeaderboardEntry.fromJson(
        item,
        rank: i + 1,
        currentUserId: isCurrent ? currentUserId : null,
      );
    });
  }
}
