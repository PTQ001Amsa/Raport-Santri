-- PATCH-21: rekam perangkat pemohon "Lupa PIN?" supaya Bagian Pengajaran bisa mengenali siapa yang meminta
-- (berguna untuk akun yang dipakai beberapa orang, mis. Majelis Kyai).
--  perangkat = ringkasan dari browser pemohon (OS, model HP bila tersedia, browser, ukuran layar)
--  agen      = header User-Agent yang diterima server (tidak bisa dipalsukan oleh isian formulir)
-- Alamat IP sengaja TIDAK disimpan.

alter table public.permintaan_pin add column if not exists perangkat text;
alter table public.permintaan_pin add column if not exists agen text;

drop function if exists public.minta_pin(text, text);

create or replace function public.minta_pin(p_email text, p_catatan text default null, p_perangkat text default null)
returns text language plpgsql security definer set search_path = public, auth as $$
declare v_agen text;
begin
  if p_email !~ '^[a-z0-9.]+@ptqamsa\.id$' or not exists (select 1 from auth.users where email = p_email
       and (banned_until is null or raw_app_meta_data ->> 'diblokir' = 'belum_ganti_pin'))
    then raise exception 'Akun tidak dikenal.'; end if;
  if exists (select 1 from public.permintaan_pin where email = p_email and status = 'menunggu') then return 'sudah'; end if;
  if (select count(*) from public.permintaan_pin where dibuat_at > now() - interval '1 day') >= 40
    then raise exception 'Terlalu banyak permintaan hari ini. Hubungi Bagian Pengajaran secara langsung.'; end if;
  begin
    v_agen := left(nullif(nullif(current_setting('request.headers', true), '')::json ->> 'user-agent', ''), 300);
  exception when others then v_agen := null; end;
  insert into public.permintaan_pin (email, catatan, perangkat, agen)
  values (p_email, left(nullif(trim(p_catatan), ''), 200), left(nullif(trim(p_perangkat), ''), 200), v_agen);
  insert into public.log_aktivitas (email, peran, kelas_id, aksi, detail)
  values (p_email, 'tamu', null, 'Meminta atur ulang PIN', left(nullif(trim(p_catatan), ''), 200));
  return 'ok';
end $$;

revoke all on function public.minta_pin(text, text, text) from public;
grant execute on function public.minta_pin(text, text, text) to anon, authenticated;
