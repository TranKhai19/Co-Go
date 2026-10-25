-- ================================================================
-- SUPABASE POSTGRESQL MIGRATION & SEED SCRIPT
-- Project: Bắt Cò DTU (Catching DTU Scammers/Fixers)
-- Campus: 120 Hoang Minh Thao, Hoa Khanh Nam, Da Nang
-- ================================================================

-- 1. Enable PostGIS & UUID extensions
CREATE EXTENSION IF NOT EXISTS postgis WITH SCHEMA extensions;
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- 2. Profiles table
CREATE TABLE IF NOT EXISTS public.profiles (
    id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    student_id VARCHAR(20) UNIQUE,
    full_name TEXT NOT NULL,
    total_catches INT DEFAULT 0,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- 3. Co Types dictionary
CREATE TABLE IF NOT EXISTS public.co_types (
    id TEXT PRIMARY KEY,
    name TEXT NOT NULL,
    title_vi TEXT NOT NULL,
    description TEXT,
    rarity VARCHAR(20) CHECK (rarity IN ('common', 'rare', 'very_rare', 'boss')),
    base_catch_rate NUMERIC(3,2) CHECK (base_catch_rate BETWEEN 0.05 AND 1.00),
    move_speed NUMERIC(3,1) DEFAULT 1.0, -- for 2D catch canvas speed
    sprite_svg TEXT -- SVG or asset identifier
);

-- 4. Active Spawns (Geospatial)
CREATE TABLE IF NOT EXISTS public.active_spawns (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    co_type_id TEXT NOT NULL REFERENCES public.co_types(id) ON DELETE CASCADE,
    geom geometry(Point, 4326) NOT NULL,
    is_active BOOLEAN DEFAULT TRUE,
    expires_at TIMESTAMPTZ DEFAULT (NOW() + INTERVAL '2 hours'),
    created_at TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_active_spawns_geom ON public.active_spawns USING GIST (geom);

-- 5. User Catches History
CREATE TABLE IF NOT EXISTS public.user_catches (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    co_type_id TEXT NOT NULL REFERENCES public.co_types(id),
    spawn_id UUID,
    caught_at TIMESTAMPTZ DEFAULT NOW(),
    lat DOUBLE PRECISION NOT NULL,
    lng DOUBLE PRECISION NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_user_catches_user_id ON public.user_catches(user_id);

-- 6. Rewards & Claim Milestones
CREATE TABLE IF NOT EXISTS public.rewards (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    title TEXT NOT NULL,
    description TEXT,
    required_catches INT NOT NULL,
    voucher_code VARCHAR(20) UNIQUE NOT NULL,
    is_claimed BOOLEAN DEFAULT FALSE,
    claimed_by UUID REFERENCES public.profiles(id),
    claimed_at TIMESTAMPTZ
);

-- 7. RLS Configuration
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.co_types ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.active_spawns ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_catches ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.rewards ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Public read co_types" ON public.co_types FOR SELECT USING (true);
CREATE POLICY "Users view own profile" ON public.profiles FOR SELECT USING (auth.uid() = id);
CREATE POLICY "Users update own profile" ON public.profiles FOR UPDATE USING (auth.uid() = id);
CREATE POLICY "Users view active spawns" ON public.active_spawns FOR SELECT USING (is_active = true AND expires_at > NOW());
CREATE POLICY "Users view own catches" ON public.user_catches FOR SELECT USING (auth.uid() = user_id);
CREATE POLICY "Users view rewards" ON public.rewards FOR SELECT USING (true);

-- 8. Anti-Cheat Catch Function (Spatial Validation via ST_DWithin / ST_Distance)
-- Max catch distance: 30 meters from spawn point
CREATE OR REPLACE FUNCTION public.catch_co(
    p_spawn_id UUID,
    p_user_lat DOUBLE PRECISION,
    p_user_lng DOUBLE PRECISION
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
    v_success BOOLEAN;
    v_random FLOAT;
BEGIN
    IF v_user_id IS NULL THEN
        RETURN jsonb_build_object('success', false, 'message', 'Chưa đăng nhập');
    END IF;

    -- Retrieve spawn point
    SELECT * INTO v_spawn 
    FROM public.active_spawns 
    WHERE id = p_spawn_id AND is_active = TRUE AND expires_at > NOW();

    IF NOT FOUND THEN
        RETURN jsonb_build_object('success', false, 'message', 'Cò này đã biến mất hoặc không tồn tại!');
    END IF;

    -- Validate distance (EPSG 4326 to Geography for meters)
    v_dist_meters := ST_Distance(
        v_spawn.geom::geography,
        ST_SetSRID(ST_MakePoint(p_user_lng, p_user_lat), 4326)::geography
    );

    IF v_dist_meters > 30.0 THEN
        RETURN jsonb_build_object(
            'success', false, 
            'message', format('Quá xa! Bạn cách mục tiêu %.1f mét (tối đa 30m).', v_dist_meters)
        );
    END IF;

    SELECT * INTO v_co_type FROM public.co_types WHERE id = v_spawn.co_type_id;

    -- Calculate Catch Probability
    v_random := random();
    IF v_random <= v_co_type.base_catch_rate THEN
        v_success := TRUE;
        
        -- Insert catch
        INSERT INTO public.user_catches (user_id, co_type_id, spawn_id, lat, lng)
        VALUES (v_user_id, v_co_type.id, v_spawn.id, p_user_lat, p_user_lng);

        -- Increment profile score
        UPDATE public.profiles 
        SET total_catches = total_catches + 1, updated_at = NOW()
        WHERE id = v_user_id;

        -- Deactivate spawn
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
            'message', format('%s đã cảnh giác và tẩu thoát!', v_co_type.name)
        );
    END IF;
END;
$$;

-- 8.1 Convenient Client View for Active Spawns (Exposes Lat/Lng directly for REST API)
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

-- Grant select on view
GRANT SELECT ON public.v_active_spawns TO authenticated, anon;

-- 9. SEED DATA: Co Types & Real Coordinates at 120 Hoang Minh Thao (DTU Hoa Khanh Nam)
INSERT INTO public.co_types (id, name, title_vi, description, rarity, base_catch_rate, move_speed) VALUES
('co_tan_sinh_vien', 'Cò Tân Sinh Viên', 'Chuyên viên mồi chài khóa mới', 'Lượn lờ phát tờ rơi, hướng dẫn linh tinh, dễ bắt.', 'common', 0.85, 1.0),
('co_chay_diem', 'Cò Chạy Điểm', 'Thánh nâng điểm giả mạo', 'Hứa hẹn bao qua môn nhưng thực tế biến mất sau khi chuyển khoản.', 'rare', 0.55, 2.2),
('co_thi_ho', 'Cò Thi Hộ', 'Bậc thầy thi kèm', 'Đeo kính đen, mang nhiều thẻ SV giả, né tránh cực nhanh.', 'very_rare', 0.35, 3.5),
('co_chua_hoc_lai', 'Cò Chúa Nợ Môn', 'Trùm cuối giảng đường', 'Boss huyền thoại xuất hiện ở sân cờ, đòi hỏi nhiều lần bao vây.', 'boss', 0.20, 4.0)
ON CONFLICT (id) DO NOTHING;

-- Realistic Coordinates around DTU 120 Hoang Minh Thao Campus
INSERT INTO public.active_spawns (co_type_id, geom, expires_at) VALUES
-- Sân trước & Cổng chính 120 Hoàng Minh Thảo
('co_tan_sinh_vien', ST_SetSRID(ST_MakePoint(108.151740, 16.060210), 4326), NOW() + INTERVAL '12 hours'),
('co_tan_sinh_vien', ST_SetSRID(ST_MakePoint(108.151910, 16.060350), 4326), NOW() + INTERVAL '12 hours'),
-- Nhà xe & Lối vào Căn-tin
('co_tan_sinh_vien', ST_SetSRID(ST_MakePoint(108.151520, 16.059950), 4326), NOW() + INTERVAL '12 hours'),
('co_chay_diem',     ST_SetSRID(ST_MakePoint(108.151350, 16.059810), 4326), NOW() + INTERVAL '12 hours'),
-- Khu giảng đường Khối A & Khối B
('co_chay_diem',     ST_SetSRID(ST_MakePoint(108.152050, 16.060520), 4326), NOW() + INTERVAL '12 hours'),
('co_thi_ho',        ST_SetSRID(ST_MakePoint(108.151620, 16.060750), 4326), NOW() + INTERVAL '12 hours'),
-- Thư viện & Khu tự học
('co_thi_ho',        ST_SetSRID(ST_MakePoint(108.152210, 16.060180), 4326), NOW() + INTERVAL '12 hours'),
-- Sân bóng / Khu giáo dục thể chất
('co_tan_sinh_vien', ST_SetSRID(ST_MakePoint(108.152450, 16.059720), 4326), NOW() + INTERVAL '12 hours'),
-- Sân trung tâm (Boss Spawn)
('co_chua_hoc_lai',  ST_SetSRID(ST_MakePoint(108.151820, 16.060280), 4326), NOW() + INTERVAL '12 hours');

-- Seed Mock Rewards
INSERT INTO public.rewards (title, description, required_catches, voucher_code) VALUES
('Trà Sữa Căn Tin Miễn Phí', 'Đổi 1 ly trà sữa trân châu tại Căn-tin cơ sở Hòa Khánh Nam', 3, 'DTU-MILKTEA-01'),
('Voucher Giảm 50% In Ấn Tài Liệu', 'Áp dụng tại tiệm in cổng trường 120 Hoàng Minh Thảo', 7, 'DTU-PRINT-50'),
('Móc Khóa Bắt Cò DTU Limited', 'Nhận trực tiếp tại văn phòng Đoàn/Hội sinh viên', 15, 'DTU-KEYRING-99')
ON CONFLICT (voucher_code) DO NOTHING;
