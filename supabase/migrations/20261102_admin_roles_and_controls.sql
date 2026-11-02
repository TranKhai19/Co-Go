-- ================================================================
-- SUPABASE MIGRATION: ADMIN ROLES & DYNAMIC GAME CONTROLS
-- Feature: Phân quyền Admin, Cấu hình số lượng Cò, Quản lý Voucher,
--          và Tự vẽ biên đa giác khuôn viên bắt Cò DTU
-- ================================================================

-- 1. Thêm cột 'role' vào bảng public.profiles nếu chưa có
ALTER TABLE public.profiles 
ADD COLUMN IF NOT EXISTS role TEXT NOT NULL DEFAULT 'user' 
CHECK (role IN ('user', 'admin'));

-- 1.1 Khởi tạo: Mặc định toàn bộ người dùng là 'user' (Sinh viên)
UPDATE public.profiles 
SET role = 'user';

-- 1.2 CHỈ DUY NHẤT 2 TÀI KHOẢN EMAIL NÀY ĐƯỢC CẤP QUYỀN ADMIN:
-- 1. tdk1902@gmail.com
-- 2. tranduykhai@dtu.edu.vn
UPDATE public.profiles 
SET role = 'admin' 
WHERE LOWER(email) = 'tdk1902@gmail.com' 
   OR LOWER(email) = 'tranduykhai@dtu.edu.vn';

-- Cập nhật trigger handle_new_user: Chỉ cấp role 'admin' cho đúng 2 email trên
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER 
LANGUAGE plpgsql 
SECURITY DEFINER 
SET search_path = public
AS $$
DECLARE
    v_role TEXT := 'user';
BEGIN
    IF LOWER(NEW.email) = 'tdk1902@gmail.com' OR LOWER(NEW.email) = 'tranduykhai@dtu.edu.vn' THEN
        v_role := 'admin';
    ELSE
        v_role := 'user';
    END IF;

    INSERT INTO public.profiles (id, email, full_name, student_id, role)
    VALUES (
        NEW.id,
        NEW.email,
        COALESCE(NEW.raw_user_meta_data->>'full_name', split_part(NEW.email, '@', 1)),
        NEW.raw_user_meta_data->>'student_id',
        v_role
    )
    ON CONFLICT (id) DO UPDATE SET
        email = EXCLUDED.email,
        role = v_role;
    RETURN NEW;
END;
$$;

-- 2. BẢNG: CAMPUS_BOUNDARIES (Lưu đa giác ranh giới do Admin tự vẽ trên bản đồ)
CREATE TABLE IF NOT EXISTS public.campus_boundaries (
    id TEXT PRIMARY KEY,
    name TEXT NOT NULL,
    short_name TEXT NOT NULL,
    address TEXT,
    center_lat DOUBLE PRECISION NOT NULL,
    center_lng DOUBLE PRECISION NOT NULL,
    polygon JSONB NOT NULL, -- Mảng tọa độ [[lat, lng], [lat, lng], ...]
    updated_by UUID REFERENCES public.profiles(id),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- Khởi tạo dữ liệu đa giác ranh giới 2 cơ sở DTU chuẩn
INSERT INTO public.campus_boundaries (id, name, short_name, address, center_lat, center_lng, polygon) VALUES
(
    'quang_trung',
    'Cơ sở 03 & K7/25 Quang Trung',
    'Quang Trung',
    '03 & K7/25 Quang Trung, P. Hải Châu 1, Q. Hải Châu, Đà Nẵng',
    16.07462, 108.22285,
    '[
        [16.07490, 108.22260],
        [16.07490, 108.22312],
        [16.07435, 108.22312],
        [16.07435, 108.22260]
    ]'::jsonb
),
(
    '120_hoang_minh_thao',
    'Cơ sở 120 Hoàng Minh Thảo',
    'Hòa Khánh Nam',
    '120 Hoàng Minh Thảo, P. Hòa Khánh Nam, Q. Liên Chiểu, Đà Nẵng',
    16.04929, 108.16010,
    '[
        [16.05072, 108.16045],
        [16.05000, 108.16065],
        [16.04930, 108.16075],
        [16.04875, 108.16065],
        [16.04845, 108.15995],
        [16.04820, 108.15890],
        [16.04800, 108.15780],
        [16.04895, 108.15740],
        [16.04915, 108.15825],
        [16.04985, 108.15805],
        [16.05025, 108.15875],
        [16.05060, 108.15950]
    ]'::jsonb
)
ON CONFLICT (id) DO UPDATE SET
    name = EXCLUDED.name,
    short_name = EXCLUDED.short_name,
    center_lat = EXCLUDED.center_lat,
    center_lng = EXCLUDED.center_lng;

-- 3. BẢNG: GAME_SETTINGS (Cấu hình số lượng Cò tối đa, bán kính hiển thị do Admin điều chỉnh)
CREATE TABLE IF NOT EXISTS public.game_settings (
    key TEXT PRIMARY KEY,
    value JSONB NOT NULL,
    description TEXT,
    updated_by UUID REFERENCES public.profiles(id),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

INSERT INTO public.game_settings (key, value, description) VALUES
('max_active_spawns', '20'::jsonb, 'Giới hạn số lượng Cò xuất hiện tối đa trên bản đồ'),
('spawn_visibility_radius', '5.0'::jsonb, 'Bán kính phát hiện Cò (mét)'),
('max_catch_distance', '2.5'::jsonb, 'Bán kính cho phép bắt Cò (mét)')
ON CONFLICT (key) DO NOTHING;

-- 4. BỔ SUNG CỘT CHO BẢNG REWARDS (Nếu chưa có)
ALTER TABLE public.rewards
ADD COLUMN IF NOT EXISTS category TEXT DEFAULT 'voucher',
ADD COLUMN IF NOT EXISTS max_claims INT DEFAULT 100,
ADD COLUMN IF NOT EXISTS is_active BOOLEAN DEFAULT TRUE;

-- 5. FUNCTION KIỂM TRA QUYỀN ADMIN (Helper check role)
CREATE OR REPLACE FUNCTION public.is_admin()
RETURNS BOOLEAN
LANGUAGE sql
SECURITY DEFINER
STABLE
AS $$
    SELECT EXISTS (
        SELECT 1 FROM public.profiles 
        WHERE id = auth.uid() AND role = 'admin'
    );
$$;

-- 6. RLS POLICIES CHO ADMIN & NGƯỜI DÙNG

-- 6.1 campus_boundaries
ALTER TABLE public.campus_boundaries ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Public read campus boundaries" ON public.campus_boundaries;
CREATE POLICY "Public read campus boundaries" ON public.campus_boundaries 
    FOR SELECT USING (true);

DROP POLICY IF EXISTS "Admin write campus boundaries" ON public.campus_boundaries;
CREATE POLICY "Admin write campus boundaries" ON public.campus_boundaries 
    FOR ALL USING (public.is_admin());

-- 6.2 game_settings
ALTER TABLE public.game_settings ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Public read game settings" ON public.game_settings;
CREATE POLICY "Public read game settings" ON public.game_settings 
    FOR SELECT USING (true);

DROP POLICY IF EXISTS "Admin write game settings" ON public.game_settings;
CREATE POLICY "Admin write game settings" ON public.game_settings 
    FOR ALL USING (public.is_admin());

-- 6.3 rewards: Admin toàn quyền INSERT/UPDATE/DELETE
DROP POLICY IF EXISTS "Admin manage rewards" ON public.rewards;
CREATE POLICY "Admin manage rewards" ON public.rewards 
    FOR ALL USING (public.is_admin());

-- 6.4 active_spawns: Admin có thể thêm/xóa/giới hạn spawns
DROP POLICY IF EXISTS "Admin manage active spawns" ON public.active_spawns;
CREATE POLICY "Admin manage active spawns" ON public.active_spawns 
    FOR ALL USING (public.is_admin());

-- 7. CẬP NHẬT REALTIME PUBLICATION
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_publication_tables 
        WHERE pubname = 'supabase_realtime' AND tablename = 'campus_boundaries'
    ) THEN
        ALTER PUBLICATION supabase_realtime ADD TABLE public.campus_boundaries;
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM pg_publication_tables 
        WHERE pubname = 'supabase_realtime' AND tablename = 'game_settings'
    ) THEN
        ALTER PUBLICATION supabase_realtime ADD TABLE public.game_settings;
    END IF;
END $$;

