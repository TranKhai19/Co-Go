-- ================================================================
-- SUPABASE MIGRATION: ADMIN ROLES & DYNAMIC GAME CONTROLS (V2)
-- Feature: Phân quyền Admin độc quyền 2 email, Cấu hình Cò tới 200 con,
--          Quản lý Kích hoạt/Tạm ẩn Voucher, Lưu đa giác khuôn viên bản đồ
-- ================================================================

-- 1. Thêm cột 'role' vào bảng public.profiles nếu chưa có
ALTER TABLE public.profiles 
ADD COLUMN IF NOT EXISTS role TEXT NOT NULL DEFAULT 'user' 
CHECK (role IN ('user', 'admin'));

-- 1.1 Đưa toàn bộ người dùng về 'user' (Sinh viên thường)
UPDATE public.profiles 
SET role = 'user';

-- 1.2 CHỈ DUY NHẤT 2 TÀI KHOẢN EMAIL NÀY ĐƯỢC CẤP QUYỀN ADMIN:
-- 1. tdk1902@gmail.com
-- 2. tranduykhai@dtu.edu.vn
UPDATE public.profiles 
SET role = 'admin' 
WHERE LOWER(email) = 'tdk1902@gmail.com' 
   OR LOWER(email) = 'tranduykhai@dtu.edu.vn';

-- Cập nhật trigger handle_new_user: Tự động gán role 'admin' chỉ cho 2 email trên khi đăng ký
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
    name TEXT,
    short_name TEXT,
    address TEXT,
    center_lat DOUBLE PRECISION,
    center_lng DOUBLE PRECISION,
    polygon JSONB NOT NULL, -- Mảng tọa độ [[lat, lng], [lat, lng], ...]
    updated_by UUID REFERENCES public.profiles(id),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- Bỏ NOT NULL trên các trường thông tin phụ để việc update polygon không bao giờ bị lỗi constraint
ALTER TABLE public.campus_boundaries 
    ALTER COLUMN name DROP NOT NULL,
    ALTER COLUMN short_name DROP NOT NULL,
    ALTER COLUMN center_lat DROP NOT NULL,
    ALTER COLUMN center_lng DROP NOT NULL;

-- Khởi tạo dữ liệu đa giác ranh giới 2 cơ sở DTU chuẩn (nếu chưa có)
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
ON CONFLICT (id) DO NOTHING;

-- 3. BẢNG: GAME_SETTINGS (Cấu hình số lượng Cò tối đa 200 con, bán kính hiển thị)
CREATE TABLE IF NOT EXISTS public.game_settings (
    key TEXT PRIMARY KEY,
    value JSONB NOT NULL,
    description TEXT,
    updated_by UUID REFERENCES public.profiles(id),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

INSERT INTO public.game_settings (key, value, description) VALUES
('max_active_spawns', '200'::jsonb, 'Giới hạn số lượng Cò xuất hiện tối đa trên bản đồ (tối đa 200 con)'),
('spawn_visibility_radius', '5.0'::jsonb, 'Bán kính phát hiện Cò (mét)'),
('max_catch_distance', '2.5'::jsonb, 'Bán kính cho phép bắt Cò (mét)')
ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value;

-- 4. BỔ SUNG CỘT CHO BẢNG REWARDS (Kèm cột is_active để Admin bật / tắt hiển thị)
ALTER TABLE public.rewards
ADD COLUMN IF NOT EXISTS category TEXT DEFAULT 'voucher',
ADD COLUMN IF NOT EXISTS max_claims INT DEFAULT 100,
ADD COLUMN IF NOT EXISTS is_active BOOLEAN NOT NULL DEFAULT TRUE;

-- 5. FUNCTION KIỂM TRA QUYỀN ADMIN (Helper check role)
-- Kiểm tra cả email trong JWT claim lẫn bảng profiles
CREATE OR REPLACE FUNCTION public.is_admin()
RETURNS BOOLEAN
LANGUAGE sql
SECURITY DEFINER
STABLE
SET search_path = public
AS $$
    SELECT (
        LOWER(COALESCE(auth.jwt()->>'email', '')) IN ('tdk1902@gmail.com', 'tranduykhai@dtu.edu.vn')
        OR EXISTS (
            SELECT 1 FROM public.profiles 
            WHERE id = auth.uid() AND role = 'admin'
        )
    );
$$;

-- 6. RLS POLICIES CHO ADMIN & NGƯỜI DÙNG

-- 6.1 campus_boundaries: Tất cả người dùng đều xem được, Admin có quyền sửa/lưu
ALTER TABLE public.campus_boundaries ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Public read campus boundaries" ON public.campus_boundaries;
CREATE POLICY "Public read campus boundaries" ON public.campus_boundaries 
    FOR SELECT TO public USING (true);

DROP POLICY IF EXISTS "Admin write campus boundaries" ON public.campus_boundaries;
CREATE POLICY "Admin write campus boundaries" ON public.campus_boundaries 
    FOR ALL TO authenticated 
    USING (public.is_admin())
    WITH CHECK (public.is_admin());

GRANT SELECT ON public.campus_boundaries TO anon, authenticated;
GRANT ALL ON public.campus_boundaries TO authenticated;

-- 6.2 game_settings
ALTER TABLE public.game_settings ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Public read game settings" ON public.game_settings;
CREATE POLICY "Public read game settings" ON public.game_settings 
    FOR SELECT TO public USING (true);

DROP POLICY IF EXISTS "Admin write game settings" ON public.game_settings;
CREATE POLICY "Admin write game settings" ON public.game_settings 
    FOR ALL TO authenticated 
    USING (public.is_admin())
    WITH CHECK (public.is_admin());

GRANT SELECT ON public.game_settings TO anon, authenticated;
GRANT ALL ON public.game_settings TO authenticated;

-- 6.3 rewards: Người thường xem được quà active, Admin xem & quản lý toàn bộ
ALTER TABLE public.rewards ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Public read active rewards" ON public.rewards;
CREATE POLICY "Public read active rewards" ON public.rewards 
    FOR SELECT TO public USING (is_active = true OR public.is_admin());

DROP POLICY IF EXISTS "Admin manage rewards" ON public.rewards;
CREATE POLICY "Admin manage rewards" ON public.rewards 
    FOR ALL TO authenticated 
    USING (public.is_admin())
    WITH CHECK (public.is_admin());

GRANT SELECT ON public.rewards TO anon, authenticated;
GRANT ALL ON public.rewards TO authenticated;

-- 6.4 active_spawns: Admin có thể thêm/xóa/giới hạn spawns
ALTER TABLE public.active_spawns ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Public read active spawns" ON public.active_spawns;
CREATE POLICY "Public read active spawns" ON public.active_spawns 
    FOR SELECT TO public USING (true);

DROP POLICY IF EXISTS "Admin manage active spawns" ON public.active_spawns;
CREATE POLICY "Admin manage active spawns" ON public.active_spawns 
    FOR ALL TO authenticated 
    USING (public.is_admin())
    WITH CHECK (public.is_admin());

GRANT SELECT ON public.active_spawns TO anon, authenticated;
GRANT ALL ON public.active_spawns TO authenticated;

-- 7. CẬP NHẬT REALTIME PUBLICATION (Đồng bộ đa giác khuôn viên cho mọi người dùng)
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

    IF NOT EXISTS (
        SELECT 1 FROM pg_publication_tables 
        WHERE pubname = 'supabase_realtime' AND tablename = 'rewards'
    ) THEN
        ALTER PUBLICATION supabase_realtime ADD TABLE public.rewards;
    END IF;
END $$;
