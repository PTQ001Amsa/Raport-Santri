-- =====================================================================
-- PATCH 02 (11 Des 2026) — PIN akun
--   * PIN = 6 angka, tidak boleh "PIN-AWAL" (PIN awal), dan tidak boleh sama dengan PIN akun lain
--   * ganti_pin(pin_baru): dipakai setiap akun untuk mengganti PIN sendiri
--   * reset_pin(email): khusus Bagian Pengajaran; mengembalikan PIN akun lain ke PIN awal dan
--     mewajibkan akun itu menggantinya lagi saat masuk (admin tidak pernah mengetahui PIN orang lain)
--   * flag app_metadata.wajib_ganti_pin = true selama akun masih memakai PIN awal
-- Aman diulang.
-- =====================================================================
create extension if not exists pgcrypto with schema extensions;

create or replace function public.ganti_pin(pin_baru text)
returns text language plpgsql security definer set search_path = public, auth, extensions as $$
declare uid uuid := auth.uid(); lama text;
begin
  if uid is null then raise exception 'Belum masuk.'; end if;
  if pin_baru !~ '^[0-9]{6}$' then raise exception 'PIN harus tepat 6 angka.'; end if;
  if pin_baru = 'PIN-AWAL' then raise exception 'PIN PIN-AWAL adalah PIN awal dan tidak boleh dipakai. Pilih PIN lain.'; end if;
  select encrypted_password into lama from auth.users where id = uid;
  if lama is not null and lama = extensions.crypt(pin_baru, lama) then
    raise exception 'PIN baru harus berbeda dari PIN saat ini.';
  end if;
  if exists (select 1 from auth.users u where u.id <> uid and u.email like '%@ptqamsa.id'
             and u.encrypted_password = extensions.crypt(pin_baru, u.encrypted_password)) then
    raise exception 'PIN ini sudah dipakai akun lain. Pilih PIN yang berbeda.';
  end if;
  update auth.users
     set encrypted_password = extensions.crypt(pin_baru, extensions.gen_salt('bf')),
         raw_app_meta_data = coalesce(raw_app_meta_data, '{}'::jsonb) - 'wajib_ganti_pin',
         updated_at = now()
   where id = uid;
  return 'ok';
end $$;
revoke all on function public.ganti_pin(text) from public, anon;
grant execute on function public.ganti_pin(text) to authenticated;

create or replace function public.reset_pin(target_email text)
returns text language plpgsql security definer set search_path = public, auth, extensions as $$
begin
  if coalesce(auth.jwt() -> 'app_metadata' ->> 'role', '') <> 'admin' then
    raise exception 'Hanya Bagian Pengajaran yang boleh mengatur ulang PIN akun lain.';
  end if;
  if target_email !~ '^(wali\.[a-z0-9]+|pimpinan)@ptqamsa\.id$' then
    raise exception 'Akun tidak dikenal.';
  end if;
  update auth.users
     set encrypted_password = extensions.crypt('PIN-AWAL', extensions.gen_salt('bf')),
         raw_app_meta_data = coalesce(raw_app_meta_data, '{}'::jsonb) || '{"wajib_ganti_pin":true}'::jsonb,
         updated_at = now()
   where email = target_email;
  if not found then raise exception 'Akun % belum dibuat.', target_email; end if;
  return 'ok';
end $$;
revoke all on function public.reset_pin(text) from public, anon;
grant execute on function public.reset_pin(text) to authenticated;

-- Bagian Pengajaran boleh menetapkan PIN akun siapa pun (6 angka, bukan PIN-AWAL, tidak kembar)
create or replace function public.set_pin(target_email text, pin_baru text)
returns text language plpgsql security definer set search_path = public, auth, extensions as $$
declare tid uuid;
begin
  if coalesce(auth.jwt() -> 'app_metadata' ->> 'role', '') <> 'admin' then
    raise exception 'Hanya Bagian Pengajaran yang boleh mengganti PIN akun lain.';
  end if;
  if target_email !~ '^(wali\.[a-z0-9]+|pimpinan)@ptqamsa\.id$' then raise exception 'Akun tidak dikenal.'; end if;
  if pin_baru !~ '^[0-9]{6}$' then raise exception 'PIN harus tepat 6 angka.'; end if;
  if pin_baru = 'PIN-AWAL' then raise exception 'Untuk PIN awal gunakan tombol "Kembalikan ke PIN awal".'; end if;
  select id into tid from auth.users where email = target_email;
  if tid is null then raise exception 'Akun % belum dibuat.', target_email; end if;
  if exists (select 1 from auth.users u where u.id <> tid and u.email like '%@ptqamsa.id'
             and u.encrypted_password = extensions.crypt(pin_baru, u.encrypted_password)) then
    raise exception 'PIN ini sudah dipakai akun lain. Pilih PIN yang berbeda.';
  end if;
  update auth.users
     set encrypted_password = extensions.crypt(pin_baru, extensions.gen_salt('bf')),
         raw_app_meta_data = coalesce(raw_app_meta_data, '{}'::jsonb) - 'wajib_ganti_pin',
         updated_at = now()
   where id = tid;
  return 'ok';
end $$;
revoke all on function public.set_pin(text, text) from public, anon;
grant execute on function public.set_pin(text, text) to authenticated;
