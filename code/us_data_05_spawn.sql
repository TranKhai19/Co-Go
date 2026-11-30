-- =====================================================================
-- US-DATA-05: Thuật toán phân bổ Spawn động theo khung giờ học
-- Chạy được nhiều lần (idempotent). Dán cả file vào Supabase SQL Editor.
-- Trước khi chạy: Database -> Extensions -> bật pg_cron
-- =====================================================================

-- Kiểm tra pg_cron đã bật chưa (bật ở Dashboard, không tạo bằng SQL)
do $do$
begin
  if not exists (select 1 from pg_extension where extname = 'pg_cron') then
    raise exception 'Chua bat pg_cron: vao Database > Extensions > bat pg_cron roi chay lai';
  end if;
end $do$;

-- =====================================================================
-- PHẦN 1: BẢNG DỮ LIỆU
-- =====================================================================

create table if not exists spawn_locations (
  id            bigint generated always as identity primary key,
  slug          text unique not null,
  name          text not null,
  base_target   int  not null default 3 check (base_target >= 0),
  is_recess_hot boolean not null default false,  -- true: Sân trường, Căn-tin
  center_lat    numeric,
  center_lng    numeric,
  radius_m      int not null default 30 check (radius_m > 0)
);

create table if not exists co_types (
  id           bigint generated always as identity primary key,
  code         text unique not null,
  name         text not null,
  base_weight  numeric not null default 1 check (base_weight >= 0),
  is_exam_type boolean not null default false,   -- true: Cò Thi Hộ
  is_active    boolean not null default true
);

create table if not exists exam_weeks (
  id         bigint generated always as identity primary key,
  name       text,
  start_date date not null,
  end_date   date not null,
  check (end_date >= start_date)
);

create table if not exists spawn_config (
  key   text primary key,
  value numeric not null
);

create table if not exists spawns (
  id          bigint generated always as identity primary key,
  co_type_id  bigint not null references co_types(id),
  location_id bigint not null references spawn_locations(id),
  spawned_at  timestamptz not null default now(),
  expires_at  timestamptz not null,
  lat         numeric,
  lng         numeric,
  is_bonus    boolean not null default false,   -- Cò sinh thêm do giờ ra chơi
  constraint chk_expires check (expires_at > spawned_at)
);

-- Phòng trường hợp bạn đã chạy bản cũ (thiếu cột)
alter table spawn_locations
  add column if not exists center_lat numeric,
  add column if not exists center_lng numeric,
  add column if not exists radius_m   int not null default 30;
alter table spawns
  add column if not exists lat numeric,
  add column if not exists lng numeric,
  add column if not exists is_bonus boolean not null default false;

create table if not exists spawn_logs (
  id        bigint generated always as identity primary key,
  ran_at    timestamptz not null default now(),
  job       text not null,           -- cleanup | cycle | cycle_skipped | error
  deleted   int  not null default 0,
  created   int  not null default 0,
  is_recess boolean,
  is_exam   boolean,
  detail    jsonb
);

create index if not exists idx_spawns_expires  on spawns (expires_at);
create index if not exists idx_spawns_location on spawns (location_id, expires_at);
create index if not exists idx_spawn_logs_ran  on spawn_logs (ran_at desc);

-- =====================================================================
-- PHẦN 2: CẤU HÌNH + DỮ LIỆU MẪU
-- =====================================================================

insert into spawn_config(key, value) values
  ('lifespan_min_minutes',    30),  -- Cò sống tối thiểu (yêu cầu 1)
  ('lifespan_max_minutes',    45),  -- Cò sống tối đa    (yêu cầu 1)
  ('recess_multiplier',        3),  -- "tăng 200%" = +200% = gấp 3. Muốn gấp 2 thì đổi thành 2
  ('exam_weight_multiplier',   3),  -- Trọng số Cò Thi Hộ x3 vào tuần thi
  ('recess_weekdays_only',     1),  -- 1: chỉ thứ 2-6, 0: cả tuần
  ('log_retention_days',       7)
on conflict (key) do nothing;

-- ĐỔI center_lat / center_lng thành tọa độ thật của trường bạn
insert into spawn_locations(slug, name, base_target, is_recess_hot, center_lat, center_lng, radius_m) values
  ('san-truong', 'Sân trường', 4, true,  16.0544, 108.2022, 40),
  ('can-tin',    'Căn-tin',    3, true,  16.0545, 108.2025, 20),
  ('thu-vien',   'Thư viện',   2, false, 16.0547, 108.2020, 15),
  ('lop-hoc',    'Lớp học',    2, false, 16.0549, 108.2023, 25)
on conflict (slug) do nothing;

insert into co_types(code, name, base_weight, is_exam_type) values
  ('co_thuong', 'Cò thường', 10, false),
  ('co_vang',   'Cò vàng',    2, false),
  ('co_thi_ho', 'Cò Thi Hộ',  1, true)
on conflict (code) do nothing;

-- =====================================================================
-- PHẦN 3: HÀM TIỆN ÍCH
-- =====================================================================

-- Đọc cấu hình; thiếu key thì báo lỗi rõ ràng thay vì trả NULL âm thầm
create or replace function get_cfg(p_key text) returns numeric
language plpgsql stable as $$
declare v numeric;
begin
  select value into v from spawn_config where key = p_key;
  if v is null then
    raise exception 'Thiếu cấu hình spawn_config.%', p_key;
  end if;
  return v;
end $$;

-- Giờ ra chơi 9h-9h30 và 15h-15h30 (giờ Việt Nam, vì server chạy UTC)
create or replace function is_recess(p_ts timestamptz default now())
returns boolean language plpgsql stable as $$
declare
  v_local timestamp := p_ts at time zone 'Asia/Ho_Chi_Minh';
  v_time  time      := (p_ts at time zone 'Asia/Ho_Chi_Minh')::time;
begin
  if get_cfg('recess_weekdays_only') = 1 and extract(isodow from v_local) > 5 then
    return false;
  end if;
  return (v_time >= time '09:00' and v_time < time '09:30')
      or (v_time >= time '15:00' and v_time < time '15:30');
end $$;

create or replace function is_exam_week(p_ts timestamptz default now())
returns boolean language sql stable as $$
  select exists (
    select 1 from exam_weeks
    where (p_ts at time zone 'Asia/Ho_Chi_Minh')::date between start_date and end_date
  );
$$;

-- Số Cò mục tiêu của 1 địa điểm tại thời điểm p_ts
create or replace function get_location_target(p_location_id bigint, p_ts timestamptz default now())
returns int language plpgsql stable as $$
declare
  v_base int;
  v_hot  boolean;
begin
  select base_target, is_recess_hot into v_base, v_hot
  from spawn_locations where id = p_location_id;

  if v_hot and is_recess(p_ts) then
    return ceil(v_base * get_cfg('recess_multiplier'))::int;
  end if;
  return v_base;
end $$;

-- Chọn loại Cò theo trọng số. random() chỉ gọi MỘT lần.
create or replace function pick_co_type(p_ts timestamptz default now())
returns bigint language plpgsql volatile as $$
declare
  v_exam  boolean := is_exam_week(p_ts);
  v_mult  numeric := get_cfg('exam_weight_multiplier');
  v_total numeric;
  v_r     numeric;
  v_id    bigint;
begin
  select sum(base_weight * case when is_exam_type and v_exam then v_mult else 1 end)
    into v_total
  from co_types where is_active;

  if v_total is null or v_total <= 0 then
    raise exception 'Không có loại Cò nào active hoặc tổng trọng số = 0';
  end if;

  v_r := random() * v_total;

  select id into v_id
  from (
    select id,
           sum(base_weight * case when is_exam_type and v_exam then v_mult else 1 end)
             over (order by id) as cum
    from co_types where is_active
  ) c
  where cum > v_r
  order by cum
  limit 1;

  return v_id;
end $$;

-- Tọa độ ngẫu nhiên đều trong hình tròn bán kính p_radius_m quanh tâm
create or replace function random_point(p_lat numeric, p_lng numeric, p_radius_m int)
returns numeric[] language plpgsql volatile as $$
declare
  v_r     double precision := p_radius_m * sqrt(random());
  v_theta double precision := random() * 2 * pi();
begin
  if p_lat is null or p_lng is null then
    return array[null, null]::numeric[];
  end if;
  return array[
    (p_lat + (v_r * cos(v_theta)) / 111320.0)::numeric,
    (p_lng + (v_r * sin(v_theta)) / (111320.0 * cos(radians(p_lat::double precision))))::numeric
  ];
end $$;

-- =====================================================================
-- PHẦN 4: JOB DỌN DẸP (yêu cầu 3)  expires_at < NOW()
-- =====================================================================

create or replace function cleanup_expired_spawns()
returns int language plpgsql as $$
declare
  v_deleted int;
begin
  delete from spawns where expires_at < now();
  get diagnostics v_deleted = row_count;

  insert into spawn_logs(job, deleted) values ('cleanup', v_deleted);
  return v_deleted;
end $$;

-- =====================================================================
-- PHẦN 5: JOB LÀM MỚI SPAWN (yêu cầu 1 + 2)
-- =====================================================================

create or replace function run_spawn_cycle()
returns jsonb language plpgsql as $$
declare
  v_loc      record;
  v_active   int;
  v_target   int;
  v_missing  int;
  v_lifespan int;
  v_pt       numeric[];
  v_created  int := 0;
  v_deleted  int;
  v_detail   jsonb := '[]'::jsonb;
  v_recess   boolean := is_recess(now());
  v_exam     boolean := is_exam_week(now());
  v_min      int := get_cfg('lifespan_min_minutes')::int;
  v_max      int := get_cfg('lifespan_max_minutes')::int;
begin
  if v_max < v_min then
    raise exception 'lifespan_max_minutes (%) nhỏ hơn lifespan_min_minutes (%)', v_max, v_min;
  end if;

  -- Chống 2 lần chạy chồng nhau (chạy tay trùng lúc cron)
  if not pg_try_advisory_xact_lock(hashtext('run_spawn_cycle')) then
    insert into spawn_logs(job) values ('cycle_skipped');
    return jsonb_build_object('skipped', true);
  end if;

  -- Dọn trước để đếm số Cò sống cho chính xác
  v_deleted := cleanup_expired_spawns();

  for v_loc in select * from spawn_locations order by id loop
    begin  -- lỗi ở 1 địa điểm không làm hỏng các địa điểm khác
      select count(*) into v_active
      from spawns
      where location_id = v_loc.id and expires_at > now();

      v_target  := get_location_target(v_loc.id, now());
      v_missing := greatest(v_target - v_active, 0);

      for i in 1..v_missing loop
        v_lifespan := v_min + floor(random() * (v_max - v_min + 1))::int;  -- 30..45 phút
        v_pt := random_point(v_loc.center_lat, v_loc.center_lng, v_loc.radius_m);

        insert into spawns (co_type_id, location_id, spawned_at, expires_at, lat, lng, is_bonus)
        values (
          pick_co_type(now()),
          v_loc.id,
          now(),
          now() + make_interval(mins => v_lifespan),
          v_pt[1], v_pt[2],
          (v_recess and v_loc.is_recess_hot)
        );
        v_created := v_created + 1;
      end loop;

      v_detail := v_detail || jsonb_build_object(
        'location', v_loc.slug, 'active_before', v_active,
        'target', v_target, 'created', v_missing);

    exception when others then
      insert into spawn_logs(job, detail)
      values ('error', jsonb_build_object('location', v_loc.slug, 'error', sqlerrm));
    end;
  end loop;

  insert into spawn_logs(job, created, deleted, is_recess, is_exam, detail)
  values ('cycle', v_created, v_deleted, v_recess, v_exam, v_detail);

  return jsonb_build_object('created', v_created, 'deleted', v_deleted,
                            'recess', v_recess, 'exam_week', v_exam, 'detail', v_detail);
end $$;

-- Xoá log cũ để bảng không phình to
create or replace function purge_old_spawn_logs()
returns int language plpgsql as $$
declare v int;
begin
  delete from spawn_logs
  where ran_at < now() - make_interval(days => get_cfg('log_retention_days')::int);
  get diagnostics v = row_count;
  return v;
end $$;

-- =====================================================================
-- PHẦN 6: LỊCH pg_cron
-- '*/15 * * * *' = phút 0,15,30,45 mỗi giờ, không phụ thuộc múi giờ, nên
-- cycle chạy ĐÚNG 9:00 và 15:00 giờ VN (lúc bắt đầu giờ ra chơi).
-- Hai job chạy song song cũng an toàn: cleanup chỉ xoá Cò đã hết hạn,
-- còn cycle chỉ đếm Cò chưa hết hạn (expires_at > now()).
-- =====================================================================

do $do$
declare r record;
begin
  for r in select jobname from cron.job
           where jobname in ('spawn-cleanup', 'spawn-cycle', 'spawn-log-purge')
  loop
    perform cron.unschedule(r.jobname);
  end loop;
end $do$;

select cron.schedule('spawn-cleanup',   '*/15 * * * *',   $$ select cleanup_expired_spawns(); $$);
select cron.schedule('spawn-cycle',     '*/15 * * * *',   $$ select run_spawn_cycle(); $$);
select cron.schedule('spawn-log-purge', '0 20 * * *',     $$ select purge_old_spawn_logs(); $$);  -- 3h sáng giờ VN

-- =====================================================================
-- PHẦN 7: BẢO MẬT (RLS) + VIEW + REALTIME CHO APP
-- =====================================================================

-- Supabase tự mở mọi hàm public thành API (rpc). Chặn client gọi hàm quản trị.
revoke execute on function run_spawn_cycle()          from public, anon, authenticated;
revoke execute on function cleanup_expired_spawns()   from public, anon, authenticated;
revoke execute on function purge_old_spawn_logs()     from public, anon, authenticated;

alter table spawns          enable row level security;
alter table spawn_locations enable row level security;
alter table co_types        enable row level security;
alter table spawn_config    enable row level security;  -- không có policy = client không đọc/ghi được
alter table exam_weeks      enable row level security;
alter table spawn_logs      enable row level security;

drop policy if exists "read active spawns" on spawns;
create policy "read active spawns" on spawns
  for select to anon, authenticated using (expires_at > now());

drop policy if exists "read locations" on spawn_locations;
create policy "read locations" on spawn_locations
  for select to anon, authenticated using (true);

drop policy if exists "read co types" on co_types;
create policy "read co types" on co_types
  for select to anon, authenticated using (true);

-- View gọn cho app: chỉ Cò còn sống, đã join sẵn tên
create or replace view active_spawns with (security_invoker = true) as
select s.id, s.lat, s.lng, s.is_bonus, s.spawned_at, s.expires_at,
       l.slug as location_slug, l.name as location_name,
       t.code as co_code,       t.name as co_name
from spawns s
join spawn_locations l on l.id = s.location_id
join co_types t        on t.id = s.co_type_id
where s.expires_at > now();

-- Realtime (bỏ qua nếu đã thêm trước đó)
do $do$
begin
  alter publication supabase_realtime add table spawns;
exception when duplicate_object or undefined_object then null;
end $do$;

-- =====================================================================
-- XONG. Kiểm tra: select * from cron.job;  select run_spawn_cycle();
-- =====================================================================
