-- =====================================================================
-- PATCH 11 (13 Des 2026) — keamanan PIN awal.
-- Akun yang masih memakai PIN awal / PIN sementara (app_metadata.wajib_ganti_pin = true)
-- tidak mendapat peran apa pun di server: tidak bisa membaca atau mengubah data,
-- hanya bisa menjalankan ganti_pin(). Berlaku juga untuk sesi yang sudah terlanjur masuk.
-- Aman diulang.
-- =====================================================================
create or replace function public.app_role() returns text
language sql stable as $$
  select case when coalesce((auth.jwt() -> 'app_metadata' ->> 'wajib_ganti_pin')::boolean, false) then ''
              else coalesce(auth.jwt() -> 'app_metadata' ->> 'role', '') end $$;

-- atur ulang PIN akun lain: pakai app_role() supaya admin ber-PIN awal juga tertahan
create or replace function public.cek_permintaan_pin(target_email text)
returns void language plpgsql security definer set search_path = public, auth as $$
begin
  if public.app_role() <> 'admin' then raise exception 'Hanya Bagian Pengajaran yang boleh mengatur ulang PIN akun lain.'; end if;
  if target_email = auth.jwt() ->> 'email' then raise exception 'Untuk akun sendiri gunakan "Ganti PIN saya".'; end if;
  if target_email !~ '^[a-z0-9.]+@ptqamsa\.id$' or not exists (select 1 from auth.users where email = target_email) then raise exception 'Akun tidak dikenal.'; end if;
  if not exists (select 1 from public.permintaan_pin where email = target_email and status = 'menunggu')
    then raise exception 'Belum ada permintaan dari pemilik akun ini. Minta pemilik akun menekan "Lupa PIN?" di halaman masuk.'; end if;
end $$;

-- rapikan hak tabel yang tidak dipakai peran anon
revoke truncate, trigger, references on public.log_aktivitas from anon;
