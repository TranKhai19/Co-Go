-- ================================================================
-- Migration: Update catch_co with Geofencing and Spatial Security
-- Description: 
--  1. Add Campus Geofencing (120 Hoang Minh Thao) R <= 250m.
--  2. Hardcode catch range <= 30m, return specific error code.
-- ================================================================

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
    
    -- Geofencing config (120 Hoang Minh Thao, center: 16.06015, 108.15180)
    v_campus_center GEOGRAPHY := ST_SetSRID(ST_MakePoint(108.15180, 16.06015), 4326)::GEOGRAPHY;
    v_user_loc GEOGRAPHY := ST_SetSRID(ST_MakePoint(p_user_lng, p_user_lat), 4326)::GEOGRAPHY;
    v_campus_dist_meters DOUBLE PRECISION;
BEGIN
    IF v_user_id IS NULL THEN
        RETURN jsonb_build_object('success', false, 'message', 'Chưa đăng nhập');
    END IF;

    -- 1. Kiểm tra Geofencing (Khuôn viên trường)
    v_campus_dist_meters := ST_Distance(v_user_loc, v_campus_center);
    IF v_campus_dist_meters > 250.0 THEN
        RETURN jsonb_build_object(
            'success', false, 
            'error_code', 'ERR_OUT_OF_CAMPUS',
            'message', 'Bạn đang ở ngoài khuôn viên 120 Hoàng Minh Thảo!'
        );
    END IF;

    -- 2. Retrieve spawn point
    SELECT * INTO v_spawn 
    FROM public.active_spawns 
    WHERE id = p_spawn_id AND is_active = TRUE AND expires_at > NOW();

    IF NOT FOUND THEN
        RETURN jsonb_build_object('success', false, 'message', 'Cò này đã biến mất hoặc không tồn tại!');
    END IF;

    -- 3. Kiểm tra khoảng cách bắt (Catch distance)
    v_dist_meters := ST_Distance(v_spawn.geom::GEOGRAPHY, v_user_loc);

    IF v_dist_meters > 30.0 THEN
        RETURN jsonb_build_object(
            'success', false, 
            'error_code', 'ERR_OUT_OF_RANGE',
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
