-- =====================================================================
-- PATCH 13 (13 Des 2026) — menutup "tebak PIN lewat Ganti PIN". Aman diulang.
-- Aturan "PIN tidak boleh sama dengan guru lain" membuat Ganti PIN bisa dipakai untuk menguji
-- apakah sebuah PIN dipakai akun lain. Maka:
-- 1. ganti_pin hanya untuk akun resmi (punya peran di app_metadata) dan dibatasi
--    10 percobaan per 15 menit per akun. Hasil dikembalikan sebagai teks ('ok' atau pesan),
--    tidak lewat error, supaya setiap percobaan tetap tercatat.
-- 2. Fungsi bantu tidak bisa dipanggil pengguna tanpa login (anon).
-- 3. Akun lama yang tidak dipakai diblokir. (Pendaftaran akun baru dimatikan di Dashboard: Authentication → Sign In / Providers.)
-- Dijalankan 13 Des 2026.
-- =====================================================================
create table if not exists public.pin_percobaan (id bigserial primary key, uid uuid not null, waktu timestamptz not null default now());
alter table public.pin_percobaan enable row level security;
revoke all on public.pin_percobaan from anon, authenticated;
create index if not exists pin_percobaan_uid_waktu on public.pin_percobaan (uid, waktu);

create or replace function public.ganti_pin(pin_baru text)
returns text language plpgsql security definer set search_path = public, auth, extensions as $$
declare v_uid uuid := auth.uid(); lama text; lemah text;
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
  perform public.catat('PIN diganti', 'oleh pemilik akun', public.app_kelas());
  return 'ok';
end $$;
revoke all on function public.ganti_pin(text) from public, anon;
grant execute on function public.ganti_pin(text) to authenticated;

-- catat masuk hanya untuk akun resmi
create or replace function public.catat_masuk() returns void
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null or coalesce(auth.jwt() -> 'app_metadata' ->> 'role', '') = '' then return; end if;
  perform public.catat('Masuk ke sistem', null, public.app_kelas());
end $$;

-- fungsi bantu: tidak untuk anon (pengguna tanpa login)
revoke all on function public.pin_lemah(text) from public, anon, authenticated;
do $$ declare f text; begin
  foreach f in array array['public.sesi_aktif()','public.kelas_santri(text)','public.boleh_isi_pesantren(text,text)',
                           'public.terkunci(text,text)','public.terkunci_pesantren(text,text)'] loop
    execute format('revoke all on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated', f);
  end loop; end $$;

-- akun lama yang tidak dipakai: blokir
update auth.users set banned_until = 'infinity' where email = 'nonaktif.kamar3pi@ptqamsa.id';
