-- =====================================================================
-- Raport Digital — BUAT AKUN LOGIN (11 akun raport akademik + akun kepesantrenan per guru) (jalankan SETELAH schema.sql & seed.sql)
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
    union all select 'pengajaran.yuni@ptqamsa.id', '{"role":"admin","guru":"YP"}'::jsonb   -- Bag. Pengajaran ke-2 (patch-07)
    union all select 'admin@ptqamsa.id', '{"role":"admin","super":true}'::jsonb   -- Admin: akses penuh + "Lihat sebagai" akun mana pun (13 Des 2026)
    union all select 'direktur@ptqamsa.id', '{"role":"pembaca","guru":"AT"}'::jsonb   -- Direktur Pesantren KH. Ahmadie Thaha: hanya melihat (13 Des 2026)
    -- raport kepesantrenan: Bagian Bahasa, Bagian Ekstrakurikuler, lalu SATU akun per guru untuk musyrif (kamar) & muhaffidh (halaqah)
    union all select 'bahasa@ptqamsa.id', '{"role":"bagian","bagian":"bahasa"}'::jsonb
    union all select 'ekskul@ptqamsa.id', '{"role":"bagian","bagian":"ekskul"}'::jsonb
    union all select distinct case k.jenis when 'kamar' then 'musyrif.' else 'tahfizh.' end || lower(k.guru_kode) || '@ptqamsa.id',
                     jsonb_build_object('role', case k.jenis when 'kamar' then 'musyrif' else 'muhaffidh' end, 'guru', k.guru_kode)
              from public.kelompok k where k.guru_kode is not null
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
