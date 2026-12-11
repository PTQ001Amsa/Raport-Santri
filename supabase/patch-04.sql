-- =====================================================================
-- PATCH 04 (12 Des 2026) — LOG AKTIVITAS
--   Dicatat otomatis oleh trigger di server (tidak bisa dilewati dari aplikasi):
--   masuk, nilai, absensi/akhlak/nasihat, terbit/buka kunci, Maharah, pengaturan, data santri/guru,
--   bank kalimat, dan PIN. Wali kelas melihat log kelasnya; Bagian Pengajaran melihat semua.
-- Aman diulang (memakai CREATE OR REPLACE).
-- =====================================================================
create table if not exists public.log_aktivitas (
  id bigint generated always as identity primary key,
  waktu timestamptz not null default now(),
  email text,
  peran text,
  kelas_id text,
  aksi text not null,
  detail text
);
create index if not exists log_aktivitas_waktu on public.log_aktivitas (waktu desc);
create index if not exists log_aktivitas_kelas on public.log_aktivitas (kelas_id, waktu desc);
alter table public.log_aktivitas enable row level security;

do $$ begin
  if not exists (select 1 from pg_policies where tablename = 'log_aktivitas' and policyname = 'log_baca') then
    create policy log_baca on public.log_aktivitas for select to authenticated
      using (public.is_admin() or (public.app_role() = 'wali' and kelas_id = public.app_kelas()));
  end if;
end $$;
grant select on public.log_aktivitas to authenticated;

-- penulis log (dipakai trigger & fungsi lain)
create or replace function public.catat(p_aksi text, p_detail text, p_kelas text)
returns void language plpgsql security definer set search_path = public as $$
begin
  insert into public.log_aktivitas (email, peran, kelas_id, aksi, detail)
  values (coalesce(auth.jwt() ->> 'email', 'sistem'), coalesce(auth.jwt() -> 'app_metadata' ->> 'role', 'sistem'), p_kelas, p_aksi, p_detail);
end $$;
revoke all on function public.catat(text, text, text) from public, anon, authenticated;

-- dipanggil aplikasi setelah berhasil masuk
create or replace function public.catat_masuk()
returns void language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then return; end if;
  perform public.catat('Masuk ke sistem', null, public.app_kelas());
end $$;
revoke all on function public.catat_masuk() from public, anon;
grant execute on function public.catat_masuk() to authenticated;

create or replace function public.f_angka(x numeric) returns text language sql immutable as $$
  select coalesce(trim(trailing '.' from trim(trailing '0' from x::text)), '—') $$;

-- NILAI
create or replace function public.log_nilai() returns trigger language plpgsql security definer set search_path = public as $$
declare r record; nm text; mp text; d text;
begin
  r := case when tg_op = 'DELETE' then old else new end;
  if tg_op = 'UPDATE' and old.ulum is not distinct from new.ulum and old.maharah is not distinct from new.maharah then return null; end if;
  select nama into nm from public.santri where id = r.santri_id;
  select nama_id into mp from public.mapel where id = r.mapel_id;
  if tg_op = 'INSERT' then d := 'Ulum ' || public.f_angka(new.ulum) || coalesce(', Maharah ' || public.f_angka(new.maharah), '');
  elsif tg_op = 'DELETE' then d := 'dihapus';
  else d := concat_ws(', ',
      case when old.ulum is distinct from new.ulum then 'Ulum ' || public.f_angka(old.ulum) || ' → ' || public.f_angka(new.ulum) end,
      case when old.maharah is distinct from new.maharah then 'Maharah ' || public.f_angka(old.maharah) || ' → ' || public.f_angka(new.maharah) end);
  end if;
  perform public.catat(case tg_op when 'INSERT' then 'Nilai diisi' when 'DELETE' then 'Nilai dihapus' else 'Nilai diubah' end,
                       coalesce(mp, r.mapel_id) || ' · ' || coalesce(nm, r.santri_id) || ': ' || d, public.kelas_santri(r.santri_id));
  return null;
end $$;
create or replace trigger trg_log_nilai after insert or update or delete on public.nilai for each row execute function public.log_nilai();

-- ABSENSI, AKHLAK, NASIHAT
create or replace function public.log_rapor() returns trigger language plpgsql security definer set search_path = public as $$
declare nm text; kid text; ab text; ak text;
begin
  if tg_op = 'DELETE' then return null; end if;
  select nama into nm from public.santri where id = new.santri_id;
  kid := public.kelas_santri(new.santri_id);
  ab := concat_ws(', ',
    case when tg_op = 'INSERT' or old.sakit is distinct from new.sakit then 'Sakit ' || coalesce(new.sakit::text, '—') end,
    case when tg_op = 'INSERT' or old.izin  is distinct from new.izin  then 'Izin '  || coalesce(new.izin::text, '—') end,
    case when tg_op = 'INSERT' or old.alpa  is distinct from new.alpa  then 'Alpa '  || coalesce(new.alpa::text, '—') end);
  ak := concat_ws(', ',
    case when (tg_op = 'INSERT' and new.ibadah is not null)   or (tg_op = 'UPDATE' and old.ibadah   is distinct from new.ibadah)   then 'Ibadah '     || public.f_angka(new.ibadah) end,
    case when (tg_op = 'INSERT' and new.suluk is not null)    or (tg_op = 'UPDATE' and old.suluk    is distinct from new.suluk)    then 'Suluk '      || public.f_angka(new.suluk) end,
    case when (tg_op = 'INSERT' and new.sosial is not null)   or (tg_op = 'UPDATE' and old.sosial   is distinct from new.sosial)   then 'Sosial '     || public.f_angka(new.sosial) end,
    case when (tg_op = 'INSERT' and new.nazhafah is not null) or (tg_op = 'UPDATE' and old.nazhafah is distinct from new.nazhafah) then 'Kebersihan ' || public.f_angka(new.nazhafah) end);
  if ab <> '' and (tg_op = 'UPDATE' or ab <> 'Sakit 0, Izin 0, Alpa 0') then perform public.catat('Absensi diubah', nm || ': ' || ab, kid); end if;
  if ak <> '' then perform public.catat('Nilai akhlak diubah', nm || ': ' || ak, kid); end if;
  if (tg_op = 'INSERT' and (new.tanbih_ar is not null or new.tanbih_id is not null))
     or (tg_op = 'UPDATE' and (old.tanbih_ar is distinct from new.tanbih_ar or old.tanbih_id is distinct from new.tanbih_id)) then
    perform public.catat('Nasihat diubah', nm, kid);
  end if;
  if tg_op = 'UPDATE' and old.deskripsi is distinct from new.deskripsi then perform public.catat('Deskripsi akhlak diubah', nm, kid); end if;
  return null;
end $$;
create or replace trigger trg_log_rapor after insert or update on public.rapor for each row execute function public.log_rapor();

-- TERBIT / BUKA KUNCI
create or replace function public.log_terbit_aktivitas() returns trigger language plpgsql security definer set search_path = public as $$
declare nk text;
begin
  select nama into nk from public.kelas where id = coalesce(new.kelas_id, old.kelas_id);
  if tg_op = 'DELETE' then perform public.catat('Kunci raport dibuka', nk || ' (versi ' || old.versi || ')', old.kelas_id);
  else perform public.catat('Raport diterbitkan', nk || ' (versi ' || new.versi || ')', new.kelas_id); end if;
  return null;
end $$;
create or replace trigger trg_log_terbit_aktivitas after insert or update or delete on public.terbit for each row execute function public.log_terbit_aktivitas();

-- MAHARAH & PENGAJAR PER MAPEL
create or replace function public.log_kelas_mapel() returns trigger language plpgsql security definer set search_path = public as $$
declare mp text; nk text;
begin
  select nama_id into mp from public.mapel where id = coalesce(new.mapel_id, old.mapel_id);
  select nama into nk from public.kelas where id = coalesce(new.kelas_id, old.kelas_id);
  if tg_op = 'INSERT' then perform public.catat('Mapel ditambahkan ke kelas', mp || ' · ' || nk, new.kelas_id);
  elsif tg_op = 'DELETE' then perform public.catat('Mapel dihapus dari kelas', mp || ' · ' || nk, old.kelas_id);
  else
    if old.pakai_maharah is distinct from new.pakai_maharah then
      perform public.catat(case when new.pakai_maharah then 'Maharah diaktifkan' else 'Maharah dinonaktifkan' end, mp || ' · ' || nk, new.kelas_id);
    end if;
    if old.guru_kode is distinct from new.guru_kode then
      perform public.catat('Pengajar mapel diubah', mp || ' · ' || nk || ': ' || coalesce(old.guru_kode, '—') || ' → ' || coalesce(new.guru_kode, '—'), new.kelas_id);
    end if;
  end if;
  return null;
end $$;
create or replace trigger trg_log_kelas_mapel after insert or update or delete on public.kelas_mapel for each row execute function public.log_kelas_mapel();

-- PENGATURAN, SANTRI, GURU, KELAS, BANK KALIMAT (perubahan oleh Bagian Pengajaran)
create or replace function public.log_induk() returns trigger language plpgsql security definer set search_path = public as $$
declare a jsonb := case when tg_op = 'INSERT' then '{}'::jsonb else to_jsonb(old) end;
        b jsonb := case when tg_op = 'DELETE' then '{}'::jsonb else to_jsonb(new) end;
        kolom text; nama text; kid text;
begin
  select string_agg(k, ', ' order by k) into kolom from (
    select key k from jsonb_each(b) where key not in ('updated_at', 'updated_by') and (a -> key) is distinct from value
    union select key from jsonb_each(a) where tg_op = 'DELETE') x;
  if kolom is null then return null; end if;
  nama := coalesce(b ->> 'nama', a ->> 'nama', b ->> 'id', a ->> 'id', b ->> 'kode', '');
  kid := case tg_table_name when 'santri' then coalesce(b ->> 'kelas_id', a ->> 'kelas_id') when 'kelas' then coalesce(b ->> 'id', a ->> 'id') end;
  perform public.catat(
    case tg_table_name when 'pengaturan' then 'Pengaturan diubah' when 'santri' then 'Data santri diubah' when 'guru' then 'Data guru diubah'
                       when 'kelas' then 'Data kelas diubah' when 'mapel' then 'Katalog mapel diubah' else 'Bank kalimat diubah' end
      || case tg_op when 'INSERT' then ' (baru)' when 'DELETE' then ' (dihapus)' else '' end,
    case when tg_table_name = 'pengaturan' then kolom else nama || case when tg_op = 'UPDATE' then ': ' || kolom else '' end end, kid);
  return null;
end $$;
create or replace trigger trg_log_pengaturan after insert or update on public.pengaturan for each row execute function public.log_induk();
create or replace trigger trg_log_santri after insert or update or delete on public.santri for each row execute function public.log_induk();
create or replace trigger trg_log_guru after insert or update or delete on public.guru for each row execute function public.log_induk();
create or replace trigger trg_log_kelas after insert or update or delete on public.kelas for each row execute function public.log_induk();
create or replace trigger trg_log_mapel after insert or update or delete on public.mapel for each row execute function public.log_induk();
create or replace trigger trg_log_bank after insert or update or delete on public.bank_kalimat for each row execute function public.log_induk();

-- PIN (fungsi PIN diperbarui agar mencatat log)
create or replace function public.ganti_pin(pin_baru text)
returns text language plpgsql security definer set search_path = public, auth, extensions as $$
declare uid uuid := auth.uid(); lama text;
begin
  if uid is null then raise exception 'Belum masuk.'; end if;
  if pin_baru !~ '^[0-9]{6}$' then raise exception 'PIN harus tepat 6 angka.'; end if;
  if pin_baru = 'PIN-AWAL' then raise exception 'PIN PIN-AWAL adalah PIN awal dan tidak boleh dipakai. Pilih PIN lain.'; end if;
  select encrypted_password into lama from auth.users where id = uid;
  if lama is not null and lama = extensions.crypt(pin_baru, lama) then raise exception 'PIN baru harus berbeda dari PIN saat ini.'; end if;
  if exists (select 1 from auth.users u where u.id <> uid and u.email like '%@ptqamsa.id'
             and u.encrypted_password = extensions.crypt(pin_baru, u.encrypted_password)) then
    raise exception 'PIN ini sudah dipakai akun lain. Pilih PIN yang berbeda.';
  end if;
  update auth.users set encrypted_password = extensions.crypt(pin_baru, extensions.gen_salt('bf')),
         raw_app_meta_data = coalesce(raw_app_meta_data, '{}'::jsonb) - 'wajib_ganti_pin', updated_at = now()
   where id = uid;
  perform public.catat('PIN diganti', 'oleh pemilik akun', public.app_kelas());
  return 'ok';
end $$;

create or replace function public.set_pin(target_email text, pin_baru text)
returns text language plpgsql security definer set search_path = public, auth, extensions as $$
declare tid uuid; kid text;
begin
  if coalesce(auth.jwt() -> 'app_metadata' ->> 'role', '') <> 'admin' then raise exception 'Hanya Bagian Pengajaran yang boleh mengganti PIN akun lain.'; end if;
  if target_email !~ '^(wali\.[a-z0-9]+|pimpinan)@ptqamsa\.id$' then raise exception 'Akun tidak dikenal.'; end if;
  if pin_baru !~ '^[0-9]{6}$' then raise exception 'PIN harus tepat 6 angka.'; end if;
  if pin_baru = 'PIN-AWAL' then raise exception 'Untuk PIN awal gunakan tombol "Kembalikan ke PIN awal".'; end if;
  select id, raw_app_meta_data ->> 'kelas' into tid, kid from auth.users where email = target_email;
  if tid is null then raise exception 'Akun % belum dibuat.', target_email; end if;
  if exists (select 1 from auth.users u where u.id <> tid and u.email like '%@ptqamsa.id'
             and u.encrypted_password = extensions.crypt(pin_baru, u.encrypted_password)) then
    raise exception 'PIN ini sudah dipakai akun lain. Pilih PIN yang berbeda.';
  end if;
  update auth.users set encrypted_password = extensions.crypt(pin_baru, extensions.gen_salt('bf')),
         raw_app_meta_data = coalesce(raw_app_meta_data, '{}'::jsonb) - 'wajib_ganti_pin', updated_at = now()
   where id = tid;
  perform public.catat('PIN ditetapkan oleh Bagian Pengajaran', target_email, kid);
  return 'ok';
end $$;

create or replace function public.reset_pin(target_email text)
returns text language plpgsql security definer set search_path = public, auth, extensions as $$
declare kid text;
begin
  if coalesce(auth.jwt() -> 'app_metadata' ->> 'role', '') <> 'admin' then raise exception 'Hanya Bagian Pengajaran yang boleh mengatur ulang PIN akun lain.'; end if;
  if target_email !~ '^(wali\.[a-z0-9]+|pimpinan)@ptqamsa\.id$' then raise exception 'Akun tidak dikenal.'; end if;
  update auth.users set encrypted_password = extensions.crypt('PIN-AWAL', extensions.gen_salt('bf')),
         raw_app_meta_data = coalesce(raw_app_meta_data, '{}'::jsonb) || '{"wajib_ganti_pin":true}'::jsonb, updated_at = now()
   where email = target_email returning raw_app_meta_data ->> 'kelas' into kid;
  if not found then raise exception 'Akun % belum dibuat.', target_email; end if;
  perform public.catat('PIN dikembalikan ke PIN awal', target_email, kid);
  return 'ok';
end $$;
