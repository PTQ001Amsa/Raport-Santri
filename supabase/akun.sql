-- =====================================================================
-- Raport Digital — PERAN AKUN
-- Langkah 1 (dasbor Supabase): Authentication -> Users -> Add user -> Create new user
--   (centang "Auto Confirm User"), password = PIN awal (6–12 angka). Buat 10 akun berikut:
--     pengajaran@ptqamsa.id      Bagian Pengajaran (admin)
--     pimpinan@ptqamsa.id        Pimpinan (lihat saja)
--     wali.1pa@ptqamsa.id        Wali Kelas 1 Putra
--     wali.2pa@ptqamsa.id        Wali Kelas 2 Putra
--     wali.3pa@ptqamsa.id        Wali Kelas 3 Putra
--     wali.intpa@ptqamsa.id      Wali Kelas Intensif
--     wali.5pa@ptqamsa.id        Wali Kelas 5 Putra
--     wali.1pi@ptqamsa.id        Wali Kelas 1 Putri
--     wali.2pi@ptqamsa.id        Wali Kelas 2 Putri
--     wali.3pi@ptqamsa.id        Wali Kelas 3 Putri
-- Langkah 2: jalankan seluruh isi file ini di SQL Editor. Aman diulang.
-- =====================================================================
update auth.users set raw_app_meta_data = coalesce(raw_app_meta_data,'{}'::jsonb) || '{"role":"admin"}'::jsonb,
  email_confirmed_at = coalesce(email_confirmed_at, now()) where email = 'pengajaran@ptqamsa.id';
update auth.users set raw_app_meta_data = coalesce(raw_app_meta_data,'{}'::jsonb) || '{"role":"pembaca"}'::jsonb,
  email_confirmed_at = coalesce(email_confirmed_at, now()) where email = 'pimpinan@ptqamsa.id';

update auth.users u set raw_app_meta_data = coalesce(u.raw_app_meta_data,'{}'::jsonb) || jsonb_build_object('role','wali','kelas',k.id),
  email_confirmed_at = coalesce(u.email_confirmed_at, now())
from public.kelas k where u.email = 'wali.' || lower(k.id) || '@ptqamsa.id';

-- Pemeriksaan: harus tampil 10 baris dengan kolom role terisi
select email, raw_app_meta_data ->> 'role' as role, raw_app_meta_data ->> 'kelas' as kelas
from auth.users where email like '%@ptqamsa.id' and (email like 'wali.%' or email in ('pengajaran@ptqamsa.id','pimpinan@ptqamsa.id'))
order by email;
