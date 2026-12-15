-- =====================================================================
-- PATCH 16 (15 Des 2026) — satu orang, satu PIN. Aman diulang.
-- Guru yang memegang beberapa akun (mis. Wali Kelas 2 Putra + Muhaffidh, keduanya Ust. Bezghy/BN)
-- cukup membuat PIN baru sekali: saat PIN diganti, akun lain milik guru yang sama ikut memakai PIN itu
-- (dan tidak lagi diminta ganti PIN). Pemilik akun = public.pemilik_akun() (kode guru / wali kelas).
-- Akun Bag. Pengajaran (peran admin) TIDAK ikut disamakan: PIN-nya tetap terpisah.
-- Akun yang terblokir tidak ikut dibuka.
-- =====================================================================
create or replace function public.sinkron_pin_pemilik(v_uid uuid) returns int
language plpgsql security definer set search_path = public, auth as $$
declare src record; n int;
begin
  select encrypted_password pw, public.pemilik_akun(raw_app_meta_data) g, raw_app_meta_data ->> 'role' r
    into src from auth.users where id = v_uid;
  if src.g is null or src.r = 'admin' then return 0; end if;
  with u as (
    update auth.users set encrypted_password = src.pw,
           raw_app_meta_data = raw_app_meta_data - 'wajib_ganti_pin', updated_at = now()
     where id <> v_uid and email like '%@ptqamsa.id' and banned_until is null
       and raw_app_meta_data ->> 'role' <> 'admin'
       and public.pemilik_akun(raw_app_meta_data) = src.g
    returning id)
  select count(*) into n from u;
  return n;
end $$;
revoke all on function public.sinkron_pin_pemilik(uuid) from public, anon, authenticated;

create or replace function public.ganti_pin(pin_baru text)
returns text language plpgsql security definer set search_path = public, auth, extensions as $$
declare v_uid uuid := auth.uid(); lama text; lemah text; n int;
begin
  if v_uid is null or not public.sesi_aktif() then return 'Sesi berakhir. Silakan masuk lagi.'; end if;
  if coalesce(auth.jwt() -> 'app_metadata' ->> 'role', '') = '' then return 'Akun ini tidak terdaftar di Raport Digital.'; end if;
  if (select count(*) from public.pin_percobaan p where p.uid = v_uid and p.waktu > now() - interval '15 minutes') >= 10 then
    return 'Terlalu banyak percobaan ganti PIN. Tunggu 15 menit lalu coba lagi.'; end if;
  insert into public.pin_percobaan (uid) values (v_uid);
  if pin_baru !~ '^[0-9]{6}$' then return 'PIN harus tepat 6 angka.'; end if;
  lemah := public.pin_lemah(pin_baru); if lemah is not null then return lemah; end if;
  select encrypted_password into lama from auth.users where id = v_uid;
  if lama is not null and lama = extensions.crypt(pin_baru, lama) then return 'PIN baru harus berbeda dari PIN saat ini.'; end if;
  if public.pin_bentrok(v_uid, pin_baru) then return 'PIN ini sudah dipakai guru lain. Pilih PIN yang berbeda.'; end if;
  update auth.users set encrypted_password = extensions.crypt(pin_baru, extensions.gen_salt('bf')),
         raw_app_meta_data = coalesce(raw_app_meta_data, '{}'::jsonb) - 'wajib_ganti_pin', updated_at = now()
   where id = v_uid;
  n := public.sinkron_pin_pemilik(v_uid);
  perform public.catat('PIN diganti', 'oleh pemilik akun' || case when n > 0 then ' · ikut dipakai ' || n || ' akun lain miliknya' else '' end, public.app_kelas());
  return 'ok';
end $$;

-- sekali jalan: akun yang masih ber-PIN awal ikut memakai PIN baru akun lain milik guru yang sama
do $$ declare r record; begin
  for r in select distinct on (public.pemilik_akun(raw_app_meta_data)) id from auth.users
            where email like '%@ptqamsa.id' and banned_until is null and raw_app_meta_data ->> 'role' <> 'admin'
              and public.pemilik_akun(raw_app_meta_data) is not null
              and not coalesce((raw_app_meta_data ->> 'wajib_ganti_pin')::boolean, false)
            order by public.pemilik_akun(raw_app_meta_data), updated_at desc
  loop
    update auth.users u set encrypted_password = s.encrypted_password, raw_app_meta_data = u.raw_app_meta_data - 'wajib_ganti_pin', updated_at = now()
      from auth.users s where s.id = r.id and u.id <> s.id and u.email like '%@ptqamsa.id' and u.banned_until is null
       and u.raw_app_meta_data ->> 'role' <> 'admin'
       and coalesce((u.raw_app_meta_data ->> 'wajib_ganti_pin')::boolean, false)
       and public.pemilik_akun(u.raw_app_meta_data) = public.pemilik_akun(s.raw_app_meta_data);
  end loop;
end $$;
