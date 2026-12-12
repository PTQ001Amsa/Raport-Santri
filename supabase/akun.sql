-- =====================================================================
-- Raport Digital — BUAT AKUN LOGIN (10 akun raport akademik + 15 akun kepesantrenan) (jalankan SETELAH schema.sql & seed.sql)
-- GANTI 'PIN_AWAL' di bawah dengan PIN awal 6 angka sebelum dijalankan (jangan simpan PIN aslinya di repo).
-- Setiap akun wajib membuat PIN baru saat pertama kali masuk (flag wajib_ganti_pin).
-- Aman diulang: akun yang sudah ada dilewati.
-- =====================================================================
do $$
declare r record; uid uuid; pin_awal text := 'PIN_AWAL';
begin
  for r in
    select 'pengajaran@ptqamsa.id' email, '{"role":"admin"}'::jsonb meta
    union all select 'pimpinan@ptqamsa.id', '{"role":"pembaca"}'::jsonb
    union all select 'wali.' || lower(k.id) || '@ptqamsa.id', jsonb_build_object('role','wali','kelas',k.id) from public.kelas k
    -- raport kepesantrenan (patch-06): Bagian Bahasa, Bagian Ekstrakurikuler, musyrif per kamar, muhaffidh per halaqah
    union all select 'bahasa@ptqamsa.id', '{"role":"bagian","bagian":"bahasa"}'::jsonb
    union all select 'ekskul@ptqamsa.id', '{"role":"bagian","bagian":"ekskul"}'::jsonb
    union all select case k.jenis when 'kamar' then 'musyrif.' else 'tahfizh.' end || replace(k.id, 'tasmi-', '') || '@ptqamsa.id',
                     jsonb_build_object('role', case k.jenis when 'kamar' then 'musyrif' else 'muhaffidh' end, 'kelompok', k.id)
              from public.kelompok k
  loop
    if exists (select 1 from auth.users where email = r.email) then continue; end if;
    uid := gen_random_uuid();
    insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
        raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
        confirmation_token, recovery_token, email_change_token_new, email_change, email_change_token_current, phone_change, phone_change_token, reauthentication_token)
    values ('00000000-0000-0000-0000-000000000000', uid, 'authenticated', 'authenticated', r.email,
        extensions.crypt(pin_awal, extensions.gen_salt('bf')), now(),
        '{"provider":"email","providers":["email"]}'::jsonb || r.meta || '{"wajib_ganti_pin":true}'::jsonb, '{}'::jsonb, now(), now(),
        '', '', '', '', '', '', '', '');
    insert into auth.identities (id, user_id, provider_id, provider, identity_data, last_sign_in_at, created_at, updated_at)
    values (gen_random_uuid(), uid, uid::text, 'email',
        jsonb_build_object('sub', uid::text, 'email', r.email, 'email_verified', true, 'phone_verified', false), now(), now(), now());
  end loop;
end $$;

select email, raw_app_meta_data ->> 'role' as role, raw_app_meta_data ->> 'kelas' as kelas
from auth.users where email like '%@ptqamsa.id' order by email;
