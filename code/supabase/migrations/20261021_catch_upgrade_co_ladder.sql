-- Catch gameplay upgrade: 4-tier Cò ladder + throw-quality bonus on catch_co.
-- Ladder (easy -> hard): co_tan_sinh_vien -> co_diem_danh_ho -> co_chay_diem -> co_thi_ho (boss)

-- 1. Cò types
INSERT INTO public.co_types (id, name, title_vi, description, rarity, base_catch_rate, move_speed) VALUES
('co_diem_danh_ho', 'Cò Điểm Danh Hộ', 'Sát thủ quẹt thẻ MyDTU',
 'Trùm hoodie, khẩu trang, cả chùm thẻ sinh viên. Lén lút men theo mép, nhắm lâu là bỏ chạy.', 'rare', 0.60, 1.8)
ON CONFLICT (id) DO NOTHING;

UPDATE public.co_types SET
    description = 'Đeo kính ngố, balo to đùng, cầm tờ rơi "bao qua môn". Hay dừng lại xem bản đồ — dễ bắt.',
    rarity = 'common', base_catch_rate = 0.85, move_speed = 1.0
WHERE id = 'co_tan_sinh_vien';

UPDATE public.co_types SET
    title_vi = 'Thánh nâng điểm "uy tín 100%"',
    description = 'Vest xám, cặp hồ sơ, dép tổ ong. Lướt giật cục, đổi hướng liên tục — phải ném đón đầu.',
    rarity = 'very_rare', base_catch_rate = 0.35, move_speed = 2.8
WHERE id = 'co_chay_diem';

UPDATE public.co_types SET
    title_vi = 'Trùm cuối "QUYẾT THI"',
    description = 'Áo cử nhân, Casio 580, bút chì khổng lồ. Giáp giấy thi chặn cú ném thường, rải công thức làm hoa mắt.',
    rarity = 'boss', base_catch_rate = 0.15, move_speed = 4.0
WHERE id = 'co_thi_ho';

-- Retire the old boss: keep the row (historic user_catches reference it) but move live spawns to Cò Thi Hộ.
UPDATE public.active_spawns SET co_type_id = 'co_thi_ho'
WHERE co_type_id = 'co_chua_hoc_lai' AND is_active = TRUE;

-- 2. catch_co with throw-quality bonus (clamped server-side to [0, 0.35]).
-- Drop the 3-arg version first so calls aren't ambiguous with the new defaulted parameter.
DROP FUNCTION IF EXISTS public.catch_co(UUID, DOUBLE PRECISION, DOUBLE PRECISION);

CREATE OR REPLACE FUNCTION public.catch_co(
    p_spawn_id UUID,
    p_user_lat DOUBLE PRECISION,
    p_user_lng DOUBLE PRECISION,
    p_catch_bonus DOUBLE PRECISION DEFAULT 0
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
    v_user_id UUID := auth.uid();
    v_spawn RECORD;
    v_dist_meters DOUBLE PRECISION;
    v_co_type RECORD;
    v_bonus DOUBLE PRECISION := LEAST(GREATEST(COALESCE(p_catch_bonus, 0), 0), 0.35);
    v_rate DOUBLE PRECISION;
BEGIN
    IF v_user_id IS NULL THEN
        RETURN jsonb_build_object('success', false, 'message', 'Chưa đăng nhập');
    END IF;

    SELECT * INTO v_spawn
    FROM public.active_spawns
    WHERE id = p_spawn_id AND is_active = TRUE AND expires_at > NOW();

    IF NOT FOUND THEN
        RETURN jsonb_build_object('success', false, 'message', 'Cò này đã biến mất hoặc không tồn tại!');
    END IF;

    v_dist_meters := ST_Distance(
        v_spawn.geom::geography,
        ST_SetSRID(ST_MakePoint(p_user_lng, p_user_lat), 4326)::geography
    );

    IF v_dist_meters > 30.0 THEN
        RETURN jsonb_build_object(
            'success', false,
            'message', format('Quá xa! Bạn cách mục tiêu %s mét (tối đa 30m).', round(v_dist_meters::numeric, 1))
        );
    END IF;

    SELECT * INTO v_co_type FROM public.co_types WHERE id = v_spawn.co_type_id;
    v_rate := LEAST(v_co_type.base_catch_rate + v_bonus, 0.98);

    IF random() <= v_rate THEN
        INSERT INTO public.user_catches (user_id, co_type_id, spawn_id, lat, lng)
        VALUES (v_user_id, v_co_type.id, v_spawn.id, p_user_lat, p_user_lng);

        UPDATE public.profiles
        SET total_catches = total_catches + 1, updated_at = NOW()
        WHERE id = v_user_id;

        UPDATE public.active_spawns SET is_active = FALSE WHERE id = v_spawn.id;

        RETURN jsonb_build_object(
            'success', true,
            'message', format('Bắt thành công %s!', v_co_type.name),
            'co_name', v_co_type.name,
            'co_type', v_co_type.id
        );
    ELSE
        RETURN jsonb_build_object(
            'success', false,
            'fled', true,
            'message', format('%s đã xé lưới tẩu thoát!', v_co_type.name)
        );
    END IF;
END;
$$;

-- 3. Rebalance Spawns to strictly follow:
-- Green (Cò Tân Sinh Viên): 55% | Blue (Cò Điểm Danh Hộ): 25% | Red (Cò Thi Hộ): 15% | Purple (Cò Chạy Điểm): 5%
TRUNCATE TABLE public.active_spawns;

INSERT INTO public.active_spawns (co_type_id, geom, expires_at) VALUES
-- Cơ sở 120 Hoàng Minh Thảo
('co_tan_sinh_vien', ST_SetSRID(ST_MakePoint(108.151740, 16.060210), 4326), NOW() + INTERVAL '12 hours'), -- Green
('co_tan_sinh_vien', ST_SetSRID(ST_MakePoint(108.151910, 16.060350), 4326), NOW() + INTERVAL '12 hours'), -- Green
('co_tan_sinh_vien', ST_SetSRID(ST_MakePoint(108.151350, 16.059810), 4326), NOW() + INTERVAL '12 hours'), -- Green
('co_tan_sinh_vien', ST_SetSRID(ST_MakePoint(108.151620, 16.060750), 4326), NOW() + INTERVAL '12 hours'), -- Green
('co_tan_sinh_vien', ST_SetSRID(ST_MakePoint(108.152450, 16.059720), 4326), NOW() + INTERVAL '12 hours'), -- Green
('co_diem_danh_ho',  ST_SetSRID(ST_MakePoint(108.151520, 16.059950), 4326), NOW() + INTERVAL '12 hours'), -- Blue
('co_diem_danh_ho',  ST_SetSRID(ST_MakePoint(108.152050, 16.060520), 4326), NOW() + INTERVAL '12 hours'), -- Blue
('co_diem_danh_ho',  ST_SetSRID(ST_MakePoint(108.152210, 16.060180), 4326), NOW() + INTERVAL '12 hours'), -- Blue
('co_thi_ho',        ST_SetSRID(ST_MakePoint(108.151820, 16.060280), 4326), NOW() + INTERVAL '12 hours'), -- Red Boss
('co_thi_ho',        ST_SetSRID(ST_MakePoint(108.151680, 16.060410), 4326), NOW() + INTERVAL '12 hours'), -- Red Boss

-- Cơ sở 03 Quang Trung
('co_tan_sinh_vien', ST_SetSRID(ST_MakePoint(108.222850, 16.074850), 4326), NOW() + INTERVAL '12 hours'), -- Green
('co_tan_sinh_vien', ST_SetSRID(ST_MakePoint(108.222650, 16.074750), 4326), NOW() + INTERVAL '12 hours'), -- Green
('co_tan_sinh_vien', ST_SetSRID(ST_MakePoint(108.222550, 16.074900), 4326), NOW() + INTERVAL '12 hours'), -- Green
('co_tan_sinh_vien', ST_SetSRID(ST_MakePoint(108.222500, 16.074650), 4326), NOW() + INTERVAL '12 hours'), -- Green
('co_tan_sinh_vien', ST_SetSRID(ST_MakePoint(108.222950, 16.074550), 4326), NOW() + INTERVAL '12 hours'), -- Green
('co_tan_sinh_vien', ST_SetSRID(ST_MakePoint(108.222750, 16.074950), 4326), NOW() + INTERVAL '12 hours'), -- Green
('co_diem_danh_ho',  ST_SetSRID(ST_MakePoint(108.222800, 16.074600), 4326), NOW() + INTERVAL '12 hours'), -- Blue
('co_diem_danh_ho',  ST_SetSRID(ST_MakePoint(108.222610, 16.074810), 4326), NOW() + INTERVAL '12 hours'), -- Blue
('co_thi_ho',        ST_SetSRID(ST_MakePoint(108.222720, 16.074720), 4326), NOW() + INTERVAL '12 hours'), -- Red Boss
('co_chay_diem',     ST_SetSRID(ST_MakePoint(108.222680, 16.074630), 4326), NOW() + INTERVAL '12 hours'); -- Purple

