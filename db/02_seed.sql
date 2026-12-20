-- ========== 1. USER CONTOH ==========
insert into public.users (id, nama, email, password_hash, role, no_hp)
values (
  '11111111-1111-1111-1111-111111111111',
  'I Ketut Tresnawan',
  'pembudidaya.demo@example.com',
  'hash_demo_ganti_saat_auth_aktif',
  'pembudidaya',
  '081234567890'
)
on conflict (email) do nothing;

-- ========== 2. HUBUNGKAN KOLAM CONTOH KE USER ==========
update public.ponds
set user_id = '11111111-1111-1111-1111-111111111111'
where user_id is null;

-- ========== 3. PERANGKAT ESP32 PER KOLAM ==========
insert into public.devices (id, pond_id, devices_code, api_key_hash, firmware_version, status, last_seen_at)
select
  case p.nama_kolam
    when 'Kolam Nila A' then '22222222-2222-2222-2222-222222222221'::uuid
    when 'Kolam Lele B' then '22222222-2222-2222-2222-222222222222'::uuid
  end,
  p.id,
  case p.nama_kolam
    when 'Kolam Nila A' then 'ESP32-POND-A-01'
    when 'Kolam Lele B' then 'ESP32-POND-B-01'
  end,
  'dev-key-12345',
  'v0.1.0-sim',
  'offline',
  null
from public.ponds p
where p.nama_kolam in ('Kolam Nila A', 'Kolam Lele B')
on conflict (devices_code) do nothing;

-- ========== 4. 4 SENSOR PER PERANGKAT ==========
-- jenis_sensor wajib sesuai check: ('ph','temperature','dissolved_oxygen','turbidity')
insert into public.sensors (device_id, jenis_sensor, model_sensor, satuan, calibration_offset, calibration_slope, last_calibrated_at)
select
  d.id,
  s.jenis_sensor,
  s.model_sensor,
  s.satuan,
  0,
  1,
  now()
from public.devices d
cross join (
  values
    ('ph', 'Analog pH Sensor', 'pH'),
    ('temperature', 'DS18B20 Waterproof', 'C'),
    ('dissolved_oxygen', 'Analog DO Sensor', 'mg/L'),
    ('turbidity', 'Turbidity Sensor', 'NTU')
) as s(jenis_sensor, model_sensor, satuan)
where d.devices_code in ('ESP32-POND-A-01', 'ESP32-POND-B-01')
  and not exists (
    select 1 from public.sensors existing
    where existing.device_id = d.id and existing.jenis_sensor = s.jenis_sensor
  );

-- ========== 5. THRESHOLDS (AMBANG BATAS) PER KOLAM ==========
-- parameter disesuaikan agar cocok dengan kolom di sensor_readings & predictions:
-- 'ph', 'temperature', 'dissolved_oxygen', 'turbidity'
insert into public.thresholds (pond_id, parameter, waspada_min, waspada_max, bahaya_min, bahaya_max)
select
  p.id,
  t.parameter,
  t.waspada_min,
  t.waspada_max,
  t.bahaya_min,
  t.bahaya_max
from public.ponds p
cross join (
  values
    ('dissolved_oxygen', 4.5, null::numeric, 3.0, null::numeric),
    ('ph',               6.5, 8.5,           6.0, 9.0),
    ('temperature',      24.0, 31.0,         20.0, 34.0),
    ('turbidity',        null::numeric, 40.0, null::numeric, 70.0)
) as t(parameter, waspada_min, waspada_max, bahaya_min, bahaya_max)
where p.nama_kolam in ('Kolam Nila A', 'Kolam Lele B')
  and not exists (
    select 1 from public.thresholds existing
    where existing.pond_id = p.id and existing.parameter = t.parameter
  );