-- =====================================================================
-- US-DATA-05: KIỂM THỬ. Chạy từng khối một trong SQL Editor.
-- 2026-10-20 là thứ 3, 2026-10-24 là thứ 7.
-- =====================================================================

-- ---------- T1: nhận diện giờ ra chơi (giờ VN) ----------
select
  is_recess('2026-10-20 09:00:00+07') as t_9h00_true,
  is_recess('2026-10-20 09:29:59+07') as t_9h29_true,
  is_recess('2026-10-20 09:30:00+07') as t_9h30_false,
  is_recess('2026-10-20 15:10:00+07') as t_15h10_true,
  is_recess('2026-10-20 12:00:00+07') as t_12h_false,
  is_recess('2026-10-20 02:10:00+00') as t_utc_0210_true,   -- = 9h10 VN, kiểm tra múi giờ
  is_recess('2026-10-24 09:10:00+07') as t_thu7_false;
-- Kỳ vọng: true, true, false, true, false, true, false

-- ---------- T2: mục tiêu số Cò (yêu cầu 2: tăng mật độ) ----------
select slug,
       get_location_target(id, '2026-10-20 09:10:00+07') as gio_ra_choi,
       get_location_target(id, '2026-10-20 10:10:00+07') as binh_thuong
from spawn_locations order by id;
-- Kỳ vọng với recess_multiplier = 3:
-- san-truong 12 | 4,  can-tin 9 | 3,  thu-vien 2 | 2,  lop-hoc 2 | 2

-- ---------- T3: vòng đời 30-45 phút (yêu cầu 1) ----------
truncate spawns;
select run_spawn_cycle();
select count(*) as so_co,
       min(round(extract(epoch from expires_at - spawned_at) / 60)) as min_phut,
       max(round(extract(epoch from expires_at - spawned_at) / 60)) as max_phut
from spawns;
-- Kỳ vọng: min_phut >= 30, max_phut <= 45

-- ---------- T4: chạy lại không spawn thừa (idempotent) ----------
select run_spawn_cycle();
select count(*) as so_co_sau_lan_2 from spawns;
-- Kỳ vọng: số Cò KHÔNG tăng so với T3 (đã đủ mục tiêu)

-- ---------- T5: Cò Thi Hộ tăng vào tuần thi (yêu cầu 2) ----------
delete from exam_weeks where name = 'TEST';
select t.code, round(100.0 * count(*) / 5000, 1) as phan_tram
from (select pick_co_type() as id from generate_series(1, 5000)) p
join co_types t on t.id = p.id
group by t.code order by phan_tram desc;
-- Kỳ vọng ngoài tuần thi: co_thuong ~76.9, co_vang ~15.4, co_thi_ho ~7.7

insert into exam_weeks(name, start_date, end_date)
values ('TEST', current_date, current_date + 6);
-- Chạy lại câu SELECT ở trên.
-- Kỳ vọng trong tuần thi: co_thuong ~66.7, co_vang ~13.3, co_thi_ho ~20.0
delete from exam_weeks where name = 'TEST';

-- ---------- T6: job dọn dẹp (yêu cầu 3) ----------
insert into spawns(co_type_id, location_id, spawned_at, expires_at, lat, lng)
select (select min(id) from co_types), (select min(id) from spawn_locations),
       now() - interval '1 hour', now() - interval '10 minutes', 16.05, 108.20;

select count(*) as truoc from spawns where expires_at < now();   -- >= 1
select cleanup_expired_spawns();                                   -- >= 1
select count(*) as sau   from spawns where expires_at < now();    -- 0

-- ---------- T7: pg_cron đã đăng ký và đang chạy ----------
select jobid, jobname, schedule, active from cron.job order by jobname;
-- Kỳ vọng 3 job: spawn-cleanup, spawn-cycle, spawn-log-purge

-- Sau khi chờ qua 1-2 mốc 15 phút:
select j.jobname, d.status, d.return_message, d.start_time
from cron.job_run_details d join cron.job j using (jobid)
order by d.start_time desc limit 10;
-- Kỳ vọng status = succeeded

-- ---------- T8: log hoạt động ----------
select ran_at, job, created, deleted, is_recess, is_exam, detail
from spawn_logs order by ran_at desc limit 10;
-- Có dòng job = 'error' thì đọc detail->>'error'

-- ---------- T9: client KHÔNG gọi được hàm quản trị ----------
-- Từ app (supabase-js, anon key) chạy: await supabase.rpc('run_spawn_cycle')
-- Kỳ vọng: lỗi "permission denied for function run_spawn_cycle"

-- =====================================================================
-- GỠ CÀI ĐẶT (bỏ comment nếu cần làm lại từ đầu)
-- =====================================================================
-- select cron.unschedule('spawn-cleanup');
-- select cron.unschedule('spawn-cycle');
-- select cron.unschedule('spawn-log-purge');
-- drop view if exists active_spawns;
-- drop table if exists spawn_logs, spawns, exam_weeks, spawn_config, co_types, spawn_locations cascade;
