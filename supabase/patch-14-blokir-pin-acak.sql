-- =====================================================================
-- PATCH 14 (13 Des 2026) — batas ganti PIN, blokir otomatis, PIN acak oleh Bag. Pengajaran. Aman diulang.
-- 1. Kamis 17 Des 2026 pukul 23.59 WIB: akun yang masih memakai PIN awal/sementara diblokir otomatis
--    (pg_cron, sekali jalan). Tanda: app_metadata.diblokir = 'belum_ganti_pin'.
-- 2. Akun terblokir tetap bisa menekan "Lupa PIN?".
-- 3. Hanya Admin & Bag. Pengajaran (peran admin) yang bisa membuka blokir dengan memberi PIN acak
--    (dibuat server, wajib diganti pemilik saat masuk). Hanya untuk akun yang terblokir atau sudah meminta.
-- Akun terblokir masih ber-PIN awal, jadi app_role() sudah kosong; sesi lama tidak perlu dihapus.
-- 4. Akun baru: Direktur Pesantren KH. Ahmadie Thaha (direktur@ptqamsa.id, peran pembaca, guru AT) — lihat akun.sql.
-- =====================================================================

-- 1. blokir akun yang belum mengganti PIN
create or replace function public.blokir_belum_ganti_pin() returns int
language plpgsql security definer set search_path = public, auth as $$
declare n int;
begin
  with b as (
    update auth.users set banned_until = 'infinity',
           raw_app_meta_data = raw_app_meta_data || '{"diblokir":"belum_ganti_pin"}'::jsonb, updated_at = now()
     where email like '%@ptqamsa.id' and banned_until is null
       and coalesce((raw_app_meta_data ->> 'wajib_ganti_pin')::boolean, false)
    returning id)
  select count(*) into n from b;
  insert into public.log_aktivitas (email, peran, kelas_id, aksi, detail)
  values ('sistem', 'sistem', null, 'Akun diblokir otomatis', n || ' akun belum mengganti PIN sampai Kamis 17 Des 2026 23.59 WIB');
  return n;
end $$;
revoke all on function public.blokir_belum_ganti_pin() from public, anon, authenticated;

-- 2. "Lupa PIN?" tetap bisa untuk akun yang terblokir karena belum ganti PIN
create or replace function public.minta_pin(p_email text, p_catatan text default null)
returns text language plpgsql security definer set search_path = public, auth as $$
begin
  if p_email !~ '^[a-z0-9.]+@ptqamsa\.id$' or not exists (select 1 from auth.users where email = p_email
       and (banned_until is null or raw_app_meta_data ->> 'diblokir' = 'belum_ganti_pin'))
    then raise exception 'Akun tidak dikenal.'; end if;
  if exists (select 1 from public.permintaan_pin where email = p_email and status = 'menunggu') then return 'sudah'; end if;
  if (select count(*) from public.permintaan_pin where dibuat_at > now() - interval '1 day') >= 40
    then raise exception 'Terlalu banyak permintaan hari ini. Hubungi Bagian Pengajaran secara langsung.'; end if;
  insert into public.permintaan_pin (email, catatan) values (p_email, left(nullif(trim(p_catatan), ''), 200));
  insert into public.log_aktivitas (email, peran, kelas_id, aksi, detail)
  values (p_email, 'tamu', null, 'Meminta atur ulang PIN', left(nullif(trim(p_catatan), ''), 200));
  return 'ok';
end $$;

-- 3a. daftar akun yang terblokir karena belum ganti PIN (untuk Admin/Bag. Pengajaran)
create or replace function public.daftar_akun_diblokir()
returns table (email text, diblokir_at timestamptz) language plpgsql stable security definer set search_path = public, auth as $$
begin
  if public.app_role() <> 'admin' then raise exception 'Hanya Admin dan Bagian Pengajaran.'; end if;
  return query select u.email::text, u.updated_at from auth.users u
   where u.raw_app_meta_data ->> 'diblokir' = 'belum_ganti_pin' order by u.email;
end $$;
revoke all on function public.daftar_akun_diblokir() from public, anon;
grant execute on function public.daftar_akun_diblokir() to authenticated;

-- 3b. buka blokir / atur ulang dengan PIN acak buatan server
create or replace function public.beri_pin_acak(target_email text)
returns text language plpgsql security definer set search_path = public, auth, extensions as $$
declare t record; p text; n int := 0; kid text;
begin
  if public.app_role() <> 'admin' then raise exception 'Hanya Admin dan Bagian Pengajaran yang boleh memberi PIN acak.'; end if;
  if target_email = auth.jwt() ->> 'email' then raise exception 'Untuk akun sendiri gunakan "Ganti PIN saya".'; end if;
  select id, raw_app_meta_data m into t from auth.users where email = target_email and email like '%@ptqamsa.id';
  if t.id is null then raise exception 'Akun tidak dikenal.'; end if;
  if coalesce(t.m ->> 'diblokir', '') <> 'belum_ganti_pin'
     and not exists (select 1 from public.permintaan_pin where email = target_email and status = 'menunggu') then
    raise exception 'PIN acak hanya untuk akun yang terblokir atau yang pemiliknya sudah menekan "Lupa PIN?".'; end if;
  loop
    n := n + 1; if n > 200 then raise exception 'Gagal membuat PIN acak. Coba lagi.'; end if;
    p := lpad((floor(random() * 900000) + 100000)::int::text, 6, '0');
    exit when public.pin_lemah(p) is null and not public.pin_bentrok(t.id, p);
  end loop;
  update auth.users set encrypted_password = extensions.crypt(p, extensions.gen_salt('bf')), banned_until = null,
         raw_app_meta_data = (coalesce(raw_app_meta_data, '{}'::jsonb) - 'diblokir') || '{"wajib_ganti_pin":true}'::jsonb, updated_at = now()
   where id = t.id;
  update public.permintaan_pin set status = 'selesai', diproses_oleh = auth.jwt() ->> 'email', diproses_at = now()
   where email = target_email and status = 'menunggu';
  kid := t.m ->> 'kelas';
  perform public.catat(case when t.m ->> 'diblokir' = 'belum_ganti_pin' then 'Blokir dibuka, PIN acak diberikan' else 'PIN acak diberikan (atas permintaan)' end, target_email, kid);
  return p;
end $$;
revoke all on function public.beri_pin_acak(text) from public, anon;
grant execute on function public.beri_pin_acak(text) to authenticated;

-- 1b. jadwal sekali jalan: Kamis 17 Des 2026 23.59 WIB = 16.59 UTC
create extension if not exists pg_cron;
select cron.schedule('blokir-belum-ganti-pin-2026', '59 16 17 12 *',
  $c$ select public.blokir_belum_ganti_pin(); select cron.unschedule('blokir-belum-ganti-pin-2026'); $c$);
