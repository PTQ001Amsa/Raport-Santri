-- =====================================================================
-- PATCH 12 (13 Des 2026) — keamanan sesi & PIN awal. Aman diulang.
-- 1. PIN awal tidak lagi tertulis di kode/repo: disimpan sebagai hash di tabel public.rahasia
--    (tanpa akses untuk anon/authenticated). Isi SEKALI lewat SQL Editor (jangan di-commit):
--      insert into public.rahasia values ('pin_awal_hash', extensions.crypt('<PIN AWAL>', extensions.gen_salt('bf')))
--        on conflict (kunci) do update set nilai = excluded.nilai;
-- 2. Sesi yang sudah dicabut (dihapus dari auth.sessions) langsung tidak punya akses,
--    walaupun token aksesnya belum kedaluwarsa.
-- 3. PIN baru tidak boleh angka kembar (111111) atau berurutan (234567, 987654).
-- 4. pengaturan.cadangan_at: kapan cadangan data terakhir diunduh (pengingat untuk Admin/Bag. Pengajaran).
-- =====================================================================
create table if not exists public.rahasia (kunci text primary key, nilai text not null);
alter table public.rahasia enable row level security;
revoke all on public.rahasia from anon, authenticated;

alter table public.pengaturan add column if not exists cadangan_at timestamptz;

-- sesi masih berlaku?
create or replace function public.sesi_aktif() returns boolean
language sql stable security definer set search_path = public, auth as $$
  select exists (select 1 from auth.sessions s
                  where s.id = nullif(auth.jwt() ->> 'session_id', '')::uuid
                    and (s.not_after is null or s.not_after > now())) $$;
revoke all on function public.sesi_aktif() from anon;
grant execute on function public.sesi_aktif() to authenticated;

create or replace function public.app_role() returns text
language sql stable as $$
  select case when coalesce((auth.jwt() -> 'app_metadata' ->> 'wajib_ganti_pin')::boolean, false) then ''
              when not public.sesi_aktif() then ''
              else coalesce(auth.jwt() -> 'app_metadata' ->> 'role', '') end $$;

-- PIN terlalu mudah / sama dengan PIN awal?
create or replace function public.pin_lemah(p text) returns text
language plpgsql stable security definer set search_path = public, extensions as $$
declare h text; naik boolean := true; turun boolean := true; i int;
begin
  select nilai into h from public.rahasia where kunci = 'pin_awal_hash';
  if h is not null and h = extensions.crypt(p, h) then return 'PIN awal tidak boleh dipakai. Pilih PIN lain.'; end if;
  if p ~ '^(\d)\1{5}$' then return 'PIN tidak boleh 6 angka yang sama.'; end if;
  for i in 2..6 loop
    if substr(p, i, 1)::int <> substr(p, i - 1, 1)::int + 1 then naik := false; end if;
    if substr(p, i, 1)::int <> substr(p, i - 1, 1)::int - 1 then turun := false; end if;
  end loop;
  if naik or turun then return 'PIN tidak boleh angka berurutan. Pilih PIN lain.'; end if;
  return null;
end $$;
revoke all on function public.pin_lemah(text) from anon, authenticated;

create or replace function public.ganti_pin(pin_baru text)
returns text language plpgsql security definer set search_path = public, auth, extensions as $$
declare uid uuid := auth.uid(); lama text; lemah text;
begin
  if uid is null or not public.sesi_aktif() then raise exception 'Sesi berakhir. Silakan masuk lagi.'; end if;
  if pin_baru !~ '^[0-9]{6}$' then raise exception 'PIN harus tepat 6 angka.'; end if;
  lemah := public.pin_lemah(pin_baru); if lemah is not null then raise exception '%', lemah; end if;
  select encrypted_password into lama from auth.users where id = uid;
  if lama is not null and lama = extensions.crypt(pin_baru, lama) then raise exception 'PIN baru harus berbeda dari PIN saat ini.'; end if;
  if public.pin_bentrok(uid, pin_baru) then raise exception 'PIN ini sudah dipakai guru lain. Pilih PIN yang berbeda.'; end if;
  update auth.users set encrypted_password = extensions.crypt(pin_baru, extensions.gen_salt('bf')),
         raw_app_meta_data = coalesce(raw_app_meta_data, '{}'::jsonb) - 'wajib_ganti_pin', updated_at = now()
   where id = uid;
  perform public.catat('PIN diganti', 'oleh pemilik akun', public.app_kelas());
  return 'ok';
end $$;

create or replace function public.set_pin(target_email text, pin_baru text)
returns text language plpgsql security definer set search_path = public, auth, extensions as $$
declare tid uuid; kid text; lemah text;
begin
  perform public.cek_permintaan_pin(target_email);
  if pin_baru !~ '^[0-9]{6}$' then raise exception 'PIN harus tepat 6 angka.'; end if;
  lemah := public.pin_lemah(pin_baru); if lemah is not null then raise exception '%', lemah; end if;
  select id, raw_app_meta_data ->> 'kelas' into tid, kid from auth.users where email = target_email;
  if public.pin_bentrok(tid, pin_baru) then raise exception 'PIN ini sudah dipakai guru lain. Pilih PIN yang berbeda.'; end if;
  update auth.users set encrypted_password = extensions.crypt(pin_baru, extensions.gen_salt('bf')),
         raw_app_meta_data = coalesce(raw_app_meta_data, '{}'::jsonb) || '{"wajib_ganti_pin":true}'::jsonb, updated_at = now()
   where id = tid;
  update public.permintaan_pin set status = 'selesai', diproses_oleh = auth.jwt() ->> 'email', diproses_at = now()
   where email = target_email and status = 'menunggu';
  perform public.catat('PIN ditetapkan oleh Bagian Pengajaran (atas permintaan)', target_email, kid);
  return 'ok';
end $$;

create or replace function public.reset_pin(target_email text)
returns text language plpgsql security definer set search_path = public, auth, extensions as $$
declare kid text; h text;
begin
  perform public.cek_permintaan_pin(target_email);
  select nilai into h from public.rahasia where kunci = 'pin_awal_hash';
  if h is null then raise exception 'PIN awal belum disetel di server. Hubungi pengelola sistem.'; end if;
  update auth.users set encrypted_password = h,
         raw_app_meta_data = coalesce(raw_app_meta_data, '{}'::jsonb) || '{"wajib_ganti_pin":true}'::jsonb, updated_at = now()
   where email = target_email returning raw_app_meta_data ->> 'kelas' into kid;
  update public.permintaan_pin set status = 'selesai', diproses_oleh = auth.jwt() ->> 'email', diproses_at = now()
   where email = target_email and status = 'menunggu';
  perform public.catat('PIN dikembalikan ke PIN awal (atas permintaan)', target_email, kid);
  return 'ok';
end $$;

-- Cabut semua sesi (semua perangkat keluar). Jalankan bila perlu:
--   delete from auth.sessions;
