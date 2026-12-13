-- =====================================================================
-- PATCH-08 (13 Des 2026)
-- PIN boleh SAMA untuk akun-akun milik guru yang sama
--   (mis. Usth. Revina: musyrif.rv@ + tahfizh.rv@; Ust. Raihan: pengajaran@ +
--    tahfizh.ri@ + wali.intpa@). PIN antar-guru tetap harus berbeda.
-- Pemilik akun: app_metadata.guru, atau wali kelas dari kelas.wali_kode.
-- Akun bersama (bahasa@, ekskul@) dan pimpinan@ tidak punya pemilik tunggal,
-- jadi PIN-nya tetap harus unik.
-- =====================================================================

create or replace function public.pemilik_akun(meta jsonb)
returns text language sql stable security definer set search_path = public as $$
  select coalesce(nullif(meta ->> 'guru', ''),
                  (select k.wali_kode from public.kelas k where k.id = meta ->> 'kelas' and meta ->> 'role' = 'wali'))
$$;
revoke all on function public.pemilik_akun(jsonb) from public, anon, authenticated;

-- true bila pin dipakai akun LAIN yang bukan milik guru yang sama
create or replace function public.pin_bentrok(tid uuid, pin text)
returns boolean language sql stable security definer set search_path = public, auth, extensions as $$
  with saya as (select public.pemilik_akun(raw_app_meta_data) g from auth.users where id = tid)
  select exists (
    select 1 from auth.users u, saya
     where u.id <> tid and u.email like '%@ptqamsa.id'
       and (saya.g is null or public.pemilik_akun(u.raw_app_meta_data) is distinct from saya.g)
       and u.encrypted_password = extensions.crypt(pin, u.encrypted_password))
$$;
revoke all on function public.pin_bentrok(uuid, text) from public, anon, authenticated;

create or replace function public.ganti_pin(pin_baru text)
returns text language plpgsql security definer set search_path = public, auth, extensions as $$
declare uid uuid := auth.uid(); lama text;
begin
  if uid is null then raise exception 'Belum masuk.'; end if;
  if pin_baru !~ '^[0-9]{6}$' then raise exception 'PIN harus tepat 6 angka.'; end if;
  if pin_baru = 'PIN-AWAL' then raise exception 'PIN PIN-AWAL adalah PIN awal dan tidak boleh dipakai. Pilih PIN lain.'; end if;
  select encrypted_password into lama from auth.users where id = uid;
  if lama is not null and lama = extensions.crypt(pin_baru, lama) then raise exception 'PIN baru harus berbeda dari PIN saat ini.'; end if;
  if public.pin_bentrok(uid, pin_baru) then
    raise exception 'PIN ini sudah dipakai guru lain. Pilih PIN yang berbeda.';
  end if;
  update auth.users set encrypted_password = extensions.crypt(pin_baru, extensions.gen_salt('bf')),
         raw_app_meta_data = coalesce(raw_app_meta_data, '{}'::jsonb) - 'wajib_ganti_pin', updated_at = now()
   where id = uid;
  perform public.catat('PIN diganti', 'oleh pemilik akun', public.app_kelas());
  return 'ok';
end $$;
revoke all on function public.ganti_pin(text) from public, anon;
grant execute on function public.ganti_pin(text) to authenticated;

create or replace function public.set_pin(target_email text, pin_baru text)
returns text language plpgsql security definer set search_path = public, auth, extensions as $$
declare tid uuid; kid text;
begin
  perform public.cek_permintaan_pin(target_email);
  if pin_baru !~ '^[0-9]{6}$' then raise exception 'PIN harus tepat 6 angka.'; end if;
  if pin_baru = 'PIN-AWAL' then raise exception 'Untuk PIN awal gunakan tombol "Kembalikan ke PIN awal".'; end if;
  select id, raw_app_meta_data ->> 'kelas' into tid, kid from auth.users where email = target_email;
  if public.pin_bentrok(tid, pin_baru) then
    raise exception 'PIN ini sudah dipakai guru lain. Pilih PIN yang berbeda.';
  end if;
  update auth.users set encrypted_password = extensions.crypt(pin_baru, extensions.gen_salt('bf')),
         raw_app_meta_data = coalesce(raw_app_meta_data, '{}'::jsonb) || '{"wajib_ganti_pin":true}'::jsonb, updated_at = now()
   where id = tid;   -- PIN sementara diketahui Bagian Pengajaran: pemilik wajib menggantinya saat masuk
  update public.permintaan_pin set status = 'selesai', diproses_oleh = auth.jwt() ->> 'email', diproses_at = now()
   where email = target_email and status = 'menunggu';
  perform public.catat('PIN ditetapkan oleh Bagian Pengajaran (atas permintaan)', target_email, kid);
  return 'ok';
end $$;
revoke all on function public.set_pin(text, text) from public, anon;
grant execute on function public.set_pin(text, text) to authenticated;
