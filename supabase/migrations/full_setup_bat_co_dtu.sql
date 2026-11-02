-- ================================================================
-- SUPABASE POSTGRESQL FULL SETUP SCRIPT
-- Project: Bắt Cò DTU (Co-Go DTU)
-- Campuses: 
--   1. 120 Hoang Minh Thao, Hoa Khanh Nam, Lien Chieu, Da Nang
--   2. 03 Quang Trung, Hai Chau, Da Nang
-- ================================================================

-- 1. EXTENSIONS
CREATE EXTENSION IF NOT EXISTS postgis WITH SCHEMA extensions;
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- 2. TABLE: PROFILES (Lưu hồ sơ người chơi & liên kết auth.users)
CREATE TABLE IF NOT EXISTS public.profiles (
    id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    email TEXT,
    student_id VARCHAR(20) UNIQUE,
    full_name TEXT NOT NULL DEFAULT 'Sinh viên DTU',
    avatar_url TEXT,
    role TEXT NOT NULL DEFAULT 'user' CHECK (role IN ('user', 'admin')),
    total_catches INT DEFAULT 0,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- Trigger tự động đồng bộ người dùng từ auth.users sang public.profiles
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER 
LANGUAGE plpgsql 
SECURITY DEFINER 
SET search_path = public
AS $$
BEGIN
  INSERT INTO public.profiles (id, email, full_name, student_id)
  VALUES (
    NEW.id,
    NEW.email,
    COALESCE(NEW.raw_user_meta_data->>'full_name', split_part(NEW.email, '@', 1)),
    NEW.raw_user_meta_data->>'student_id'
  )
  ON CONFLICT (id) DO NOTHING;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

-- 3. TABLE: CO TYPES (Từ điển các loại Cò)
CREATE TABLE IF NOT EXISTS public.co_types (
    id TEXT PRIMARY KEY,
    name TEXT NOT NULL,
    title_vi TEXT NOT NULL,
    description TEXT,
    rarity VARCHAR(20) CHECK (rarity IN ('common', 'rare', 'very_rare', 'boss')),
    base_catch_rate NUMERIC(3,2) CHECK (base_catch_rate BETWEEN 0.05 AND 1.00),
    move_speed NUMERIC(3,1) DEFAULT 1.0,
    sprite_svg TEXT
);

-- 4. TABLE: ACTIVE SPAWNS (Điểm xuất hiện Cò thời gian thực)
CREATE TABLE IF NOT EXISTS public.active_spawns (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    co_type_id TEXT NOT NULL REFERENCES public.co_types(id) ON DELETE CASCADE,
    geom geometry(Point, 4326) NOT NULL,
    is_active BOOLEAN DEFAULT TRUE,
    expires_at TIMESTAMPTZ DEFAULT (NOW() + INTERVAL '2 hours'),
    created_at TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_active_spawns_geom ON public.active_spawns USING GIST (geom);

-- View hỗ trợ Client Flutter lấy trực tiếp Lat/Lng qua REST API
CREATE OR REPLACE VIEW public.v_active_spawns AS
SELECT 
    s.id,
    s.co_type_id,
    s.is_active,
    s.expires_at,
    s.created_at,
    ST_Y(s.geom) AS lat,
    ST_X(s.geom) AS lng,
    t.name AS co_name,
    t.title_vi,
    t.description,
    t.rarity,
    t.base_catch_rate,
    t.move_speed
FROM public.active_spawns s
JOIN public.co_types t ON s.co_type_id = t.id
WHERE s.is_active = TRUE AND s.expires_at > NOW();

-- 5. TABLE: USER CATCHES (Nhật ký bắt Cò của sinh viên)
CREATE TABLE IF NOT EXISTS public.user_catches (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    co_type_id TEXT NOT NULL REFERENCES public.co_types(id),
    spawn_id TEXT,
    caught_at TIMESTAMPTZ DEFAULT NOW(),
    lat DOUBLE PRECISION NOT NULL,
    lng DOUBLE PRECISION NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_user_catches_user_id ON public.user_catches(user_id);

-- 6. TABLE: REWARDS (Danh mục phần thưởng & Voucher đổi quà)
CREATE TABLE IF NOT EXISTS public.rewards (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    title TEXT NOT NULL,
    description TEXT,
    required_catches INT NOT NULL,
    voucher_code VARCHAR(50) UNIQUE NOT NULL,
    is_claimed BOOLEAN DEFAULT FALSE,
    claimed_by UUID REFERENCES public.profiles(id),
    claimed_at TIMESTAMPTZ
);

-- 7. VIEW: LEADERBOARD (Bảng xếp hạng thợ săn xuất sắc)
CREATE OR REPLACE VIEW public.v_leaderboard AS
SELECT 
    p.id AS user_id,
    p.full_name,
    p.student_id,
    p.total_catches,
    RANK() OVER (ORDER BY p.total_catches DESC) AS rank
FROM public.profiles p
ORDER BY p.total_catches DESC;

-- 8. ROW LEVEL SECURITY (RLS)
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.co_types ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.active_spawns ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_catches ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.rewards ENABLE ROW LEVEL SECURITY;

-- Cấp quyền truy cập RLS
DROP POLICY IF EXISTS "Public read profiles" ON public.profiles;
CREATE POLICY "Public read profiles" ON public.profiles FOR SELECT USING (true);

DROP POLICY IF EXISTS "Users update own profile" ON public.profiles;
CREATE POLICY "Users update own profile" ON public.profiles FOR UPDATE USING (auth.uid() = id);

DROP POLICY IF EXISTS "Public read co_types" ON public.co_types;
CREATE POLICY "Public read co_types" ON public.co_types FOR SELECT USING (true);

DROP POLICY IF EXISTS "Public view active spawns" ON public.active_spawns;
CREATE POLICY "Public view active spawns" ON public.active_spawns FOR SELECT USING (is_active = true AND expires_at > NOW());

DROP POLICY IF EXISTS "Users view own catches" ON public.user_catches;
CREATE POLICY "Users view own catches" ON public.user_catches FOR SELECT USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users insert own catches" ON public.user_catches;
CREATE POLICY "Users insert own catches" ON public.user_catches FOR INSERT WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "Public view rewards" ON public.rewards;
CREATE POLICY "Public view rewards" ON public.rewards FOR SELECT USING (true);

GRANT SELECT ON public.v_active_spawns TO authenticated, anon;
GRANT SELECT ON public.v_leaderboard TO authenticated, anon;

-- 9. RPC FUNCTION: CATCH CO (Server-side validation, Geofence & Anti-cheat)
DROP FUNCTION IF EXISTS public.catch_co(UUID, DOUBLE PRECISION, DOUBLE PRECISION);
DROP FUNCTION IF EXISTS public.catch_co(UUID, DOUBLE PRECISION, DOUBLE PRECISION, DOUBLE PRECISION);
DROP FUNCTION IF EXISTS public.catch_co(TEXT, DOUBLE PRECISION, DOUBLE PRECISION);
DROP FUNCTION IF EXISTS public.catch_co(TEXT, DOUBLE PRECISION, DOUBLE PRECISION, DOUBLE PRECISION);

CREATE OR REPLACE FUNCTION public.catch_co(
    p_spawn_id TEXT,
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
    v_random FLOAT;
    
    -- DTU Campus Polygons (Đường viền bao quanh toàn bộ khuôn viên trường)
    -- 1. Cơ sở 03 & K7/25 Quang Trung (Khối nhà 03 & hẻm K7/25)
    v_qt_poly  GEOGRAPHY := ST_GeogFromText('SRID=4326;POLYGON((108.22260 16.07490, 108.22312 16.07490, 108.22312 16.07435, 108.22260 16.07435, 108.22260 16.07490))'); 
    -- 2. Cơ sở 120 Hoàng Minh Thảo (Bao trọn Tòa C, Tòa D, Tòa G, Tòa F, TT Điện Điện Tử, Sân trường)
    v_hmt_poly GEOGRAPHY := ST_GeogFromText('SRID=4326;POLYGON((' ||
        '108.16045 16.05072, 108.16065 16.05000, 108.16075 16.04930, 108.16065 16.04875, ' ||
        '108.15995 16.04845, 108.15890 16.04820, 108.15780 16.04800, 108.15740 16.04895, ' ||
        '108.15825 16.04915, 108.15805 16.04985, 108.15875 16.05025, 108.15950 16.05060, ' ||
        '108.16045 16.05072))');
    v_user_loc GEOGRAPHY := ST_SetSRID(ST_MakePoint(p_user_lng, p_user_lat), 4326)::GEOGRAPHY;
    v_is_inside BOOLEAN;
BEGIN
    IF v_user_id IS NULL THEN
        RETURN jsonb_build_object('success', false, 'message', 'Chưa đăng nhập');
    END IF;

    -- 1. Geofence Check: Kiểm tra người dùng có đang ở trong hoặc cách đường viền khuôn viên <= 5 mét không:
    --    - Ra khỏi khuôn viên quá 5m sẽ bị từ chối bắt Cò ngay lập tức
    v_is_inside := ST_DWithin(v_user_loc, v_qt_poly, 5.0)
                OR ST_DWithin(v_user_loc, v_hmt_poly, 5.0);

    IF NOT v_is_inside THEN
        RETURN jsonb_build_object(
            'success', false, 
            'error_code', 'ERR_OUT_OF_CAMPUS',
            'message', 'Bạn đang ở ngoài khuôn viên trường ĐH Duy Tân (Cơ sở 03 & K7/25 Quang Trung hoặc 120 Hoàng Minh Thảo)!'
        );
    END IF;

    -- 2. Kiểm tra điểm Spawn còn hoạt động không
    SELECT * INTO v_spawn 
    FROM public.active_spawns 
    WHERE id::TEXT = p_spawn_id AND is_active = TRUE AND expires_at > NOW();

    IF NOT FOUND THEN
        -- Nếu là local spawn ID (ví dụ: 'sp-qt-001'), tìm loại Cò tương ứng hoặc mặc định
        SELECT * INTO v_co_type FROM public.co_types WHERE id = 'co_tan_sinh_vien';
    ELSE
        SELECT * INTO v_co_type FROM public.co_types WHERE id = v_spawn.co_type_id;
    END IF;

    -- 3. Kiểm tra khoảng cách bắt (Tối đa 30m từ vị trí người chơi tới Cò)
    v_dist_meters := ST_Distance(v_spawn.geom::GEOGRAPHY, v_user_loc);
    IF v_dist_meters > 30.0 THEN
        RETURN jsonb_build_object(
            'success', false, 
            'error_code', 'ERR_OUT_OF_RANGE',
            'message', format('Quá xa! Bạn cách mục tiêu %.1f mét (tối đa 30m).', v_dist_meters)
        );
    END IF;

    -- 4. Tính toán tỷ lệ bắt (Base Catch Rate + Throw Quality Bonus)
    SELECT * INTO v_co_type FROM public.co_types WHERE id = v_spawn.co_type_id;
    v_rate := LEAST(v_co_type.base_catch_rate + v_bonus, 0.95);
    v_random := random();

    IF v_random <= v_rate THEN
        -- Bắt thành công: Lưu nhật ký
        INSERT INTO public.user_catches (user_id, co_type_id, spawn_id, lat, lng)
        VALUES (v_user_id, v_co_type.id, p_spawn_id, p_user_lat, p_user_lng);

        -- Cộng điểm thợ săn vào profile
        UPDATE public.profiles 
        SET total_catches = total_catches + 1, updated_at = NOW()
        WHERE id = v_user_id;

        -- Deactivate con Cò vừa bắt nếu có trong active_spawns
        IF v_spawn.id IS NOT NULL THEN
            UPDATE public.active_spawns SET is_active = FALSE WHERE id = v_spawn.id;
        END IF;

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
            'message', format('%s đã cảnh giác và tẩu thoát!', v_co_type.name)
        );
    END IF;
END;
$$;

-- 10. SEED DATA (Dữ liệu mẫu khởi tạo)

-- 10.1 Các loại Cò (4 Bậc theo cốt truyện DTU)
INSERT INTO public.co_types (id, name, title_vi, description, rarity, base_catch_rate, move_speed) VALUES
('co_tan_sinh_vien', 'Cò Tân Sinh Viên', 'Chuyên viên mồi chài khóa mới',
 'Đeo kính ngố, balo to đùng, cầm tờ rơi "bao qua môn". Hay dừng lại xem bản đồ — dễ bắt.', 'common', 0.85, 1.0),
('co_diem_danh_ho', 'Cò Điểm Danh Hộ', 'Sát thủ quẹt thẻ MyDTU',
 'Trùm hoodie, khẩu trang, cả chùm thẻ sinh viên. Lén lút men theo mép, nhắm lâu là bỏ chạy.', 'rare', 0.60, 1.8),
('co_chay_diem', 'Cò Chạy Điểm', 'Thánh nâng điểm "uy tín 100%"',
 'Vest xám, cặp hồ sơ, dép tổ ong. Lướt giật cục, đổi hướng liên tục — phải ném đón đầu.', 'very_rare', 0.35, 2.8),
('co_thi_ho', 'Cò Thi Hộ', 'Trùm cuối "QUYẾT THI"',
 'Áo cử nhân, Casio 580, bút chì khổng lồ. Giáp giấy thi chặn cú ném thường, rải công thức làm hoa mắt.', 'boss', 0.15, 4.0)
ON CONFLICT (id) DO UPDATE SET
    name = EXCLUDED.name,
    title_vi = EXCLUDED.title_vi,
    description = EXCLUDED.description,
    rarity = EXCLUDED.rarity,
    base_catch_rate = EXCLUDED.base_catch_rate,
    move_speed = EXCLUDED.move_speed;

-- 10.2 Tọa độ xuất hiện thực tế quanh khuôn viên 120 Hoàng Minh Thảo
INSERT INTO public.active_spawns (co_type_id, geom, expires_at) VALUES
-- Cổng chính & Sân trước
('co_tan_sinh_vien', ST_SetSRID(ST_MakePoint(108.151740, 16.060210), 4326), NOW() + INTERVAL '24 hours'),
('co_tan_sinh_vien', ST_SetSRID(ST_MakePoint(108.151910, 16.060350), 4326), NOW() + INTERVAL '24 hours'),
-- Nhà xe & Lối vào Căn-tin
('co_diem_danh_ho',  ST_SetSRID(ST_MakePoint(108.151520, 16.059950), 4326), NOW() + INTERVAL '24 hours'),
('co_chay_diem',     ST_SetSRID(ST_MakePoint(108.151350, 16.059810), 4326), NOW() + INTERVAL '24 hours'),
-- Khu giảng đường Khối A & Khối B
('co_diem_danh_ho',  ST_SetSRID(ST_MakePoint(108.152050, 16.060520), 4326), NOW() + INTERVAL '24 hours'),
('co_chay_diem',     ST_SetSRID(ST_MakePoint(108.151620, 16.060750), 4326), NOW() + INTERVAL '24 hours'),
-- Thư viện & Sân bóng
('co_tan_sinh_vien', ST_SetSRID(ST_MakePoint(108.152210, 16.060180), 4326), NOW() + INTERVAL '24 hours'),
('co_diem_danh_ho',  ST_SetSRID(ST_MakePoint(108.152450, 16.059720), 4326), NOW() + INTERVAL '24 hours'),
-- Sân trung tâm (Boss Cò Thi Hộ)
('co_thi_ho',        ST_SetSRID(ST_MakePoint(108.151820, 16.060280), 4326), NOW() + INTERVAL '24 hours');

-- 10.3 Phần thưởng đổi Voucher
INSERT INTO public.rewards (title, description, required_catches, voucher_code) VALUES
('Trà Sữa Căn Tin Miễn Phí', 'Đổi 1 ly trà sữa trân châu tại Căn-tin cơ sở Hòa Khánh Nam', 3, 'DTU-MILKTEA-01'),
('Voucher Giảm 50% In Ấn Tài Liệu', 'Áp dụng tại tiệm in cổng trường 120 Hoàng Minh Thảo', 7, 'DTU-PRINT-50'),
('Móc Khóa Bắt Cò DTU Limited', 'Nhận trực tiếp tại văn phòng Đoàn/Hội sinh viên', 15, 'DTU-KEYRING-99')
ON CONFLICT (voucher_code) DO NOTHING;

-- 11. BẬT SUPABASE REALTIME (Cho phép lắng nghe thay đổi Cò xuất hiện/biến mất)
ALTER PUBLICATION supabase_realtime ADD TABLE public.active_spawns;
