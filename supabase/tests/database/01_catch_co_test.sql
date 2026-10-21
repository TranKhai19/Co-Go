BEGIN;
-- Khai báo cho pgTAP biết chúng ta có 2 bài test
SELECT plan(2);

-- Tạo một function helper để test logic an toàn
CREATE OR REPLACE FUNCTION test_catch_co() RETURNS void AS $$
DECLARE
    v_test_spawn_id UUID;
    v_result JSONB;
BEGIN
    -- 1. Thiết lập auth.uid() giả cho phiên test này
    PERFORM set_config('request.jwt.claims', '{"sub": "11111111-1111-1111-1111-111111111111"}', true);
    
    -- Thêm dữ liệu giả: Profile user
    INSERT INTO auth.users (id) VALUES ('11111111-1111-1111-1111-111111111111') ON CONFLICT DO NOTHING;
    INSERT INTO public.profiles (id, full_name) VALUES ('11111111-1111-1111-1111-111111111111', 'Test User') ON CONFLICT DO NOTHING;

    -- Thêm dữ liệu giả: 1 con cò nằm ngay giữa DTU
    INSERT INTO public.active_spawns (co_type_id, geom, expires_at)
    VALUES ('co_tan_sinh_vien', ST_SetSRID(ST_MakePoint(108.15180, 16.06015), 4326), NOW() + INTERVAL '1 hour')
    RETURNING id INTO v_test_spawn_id;

    -- ==========================================
    -- TEST 1: Người dùng ở ngoài 250m (Ví dụ: Hà Nội)
    -- ==========================================
    v_result := public.catch_co(v_test_spawn_id, 21.0285, 105.8542);
    
    -- Dùng pgTAP ok() để kiểm tra
    PERFORM ok(
        (v_result->>'error_code') = 'ERR_OUT_OF_CAMPUS',
        'Test 1: Phải báo lỗi ERR_OUT_OF_CAMPUS khi ở quá xa khuôn viên trường'
    );

    -- ==========================================
    -- TEST 2: Người dùng ở trong trường, nhưng cách Cò 100m (vượt mức 30m)
    -- ==========================================
    -- 16.06105, 108.15180 cách tâm ~100m về phía Bắc
    v_result := public.catch_co(v_test_spawn_id, 16.06105, 108.15180);
    
    PERFORM ok(
        (v_result->>'error_code') = 'ERR_OUT_OF_RANGE',
        'Test 2: Phải báo lỗi ERR_OUT_OF_RANGE khi ở cách cò trên 30m'
    );

END;
$$ LANGUAGE plpgsql;

-- Chạy hàm test
SELECT test_catch_co();

-- Hoàn tất test và in kết quả
SELECT * FROM finish();
ROLLBACK;
