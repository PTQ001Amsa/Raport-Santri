-- CATATAN (13 Des 2026): fungsi PIN di file ini sudah digantikan patch-12-sesi-pin.sql. Pada instalasi baru,
-- jalankan patch-12 sesudah file ini lalu isi hash PIN awal di tabel public.rahasia (lihat petunjuk di patch-12).
-- =====================================================================
-- Raport Digital PTQ AMSA 001 — SKEMA DATABASE SUPABASE
-- Jalankan SELURUH isi file ini di dasbor Supabase: SQL Editor -> New query -> Run.
-- Setelah itu jalankan seed.sql (data awal), lalu akun.sql (peran akun).
-- Aman dijalankan ulang.
-- =====================================================================

-- 1) TABEL INDUK --------------------------------------------------------
create table if not exists public.pengaturan (
  id int primary key default 1 check (id = 1),
  tahun_ajaran text not null default '2026/2027',
  semester int not null default 1 check (semester in (1,2)),
  tanggal_raport date,
  tempat text not null default 'Bogor',
  bobot_quran int not null default 20 check (bobot_quran between 0 and 100),
  kkm int not null default 75,
  kepala_kode text,          -- Kepala Mu'adalah Mu'allimien (kode guru)
  pengasuh_kode text,        -- Pengasuh Pesantren (kode guru)
  updated_at timestamptz not null default now()
);

create table if not exists public.guru (
  kode text primary key,
  nama text not null,
  nama_ar text,
  pp text check (pp in ('Pa','Pi')),
  nik text,
  aktif boolean not null default true,
  updated_at timestamptz not null default now()
);

create table if not exists public.kelas (
  id text primary key,                 -- 1Pa, 2Pi, IntPa, ...
  nama text not null,
  nama_ar text,
  pp text not null check (pp in ('Pa','Pi')),
  wali_kode text references public.guru(kode) on update cascade,
  urutan int not null default 0,
  updated_at timestamptz not null default now()
);

-- katalog baris raport (mata pelajaran)
create table if not exists public.mapel (
  id text primary key,
  kelompok text not null check (kelompok in ('islam','arab','inggris','indo','alam','sosial','mahad')),
  nama_ar text not null,
  nama_id text not null,
  urutan int not null default 0,
  updated_at timestamptz not null default now()
);

-- mapel yang diajarkan di setiap kelas
create table if not exists public.kelas_mapel (
  kelas_id text not null references public.kelas(id) on delete cascade on update cascade,
  mapel_id text not null references public.mapel(id) on delete cascade on update cascade,
  guru_kode text references public.guru(kode) on update cascade on delete set null,
  pakai_maharah boolean not null default false,
  updated_at timestamptz not null default now(),
  primary key (kelas_id, mapel_id)
);

create table if not exists public.santri (
  id text primary key,
  nama text not null,
  nama_ar text,
  nisn text,
  nis text,              -- nomor induk
  nik text,
  kelas_id text not null references public.kelas(id) on update cascade,
  pp text not null check (pp in ('Pa','Pi')),
  urutan int not null default 0,
  aktif boolean not null default true,
  updated_at timestamptz not null default now()
);

create table if not exists public.bank_kalimat (
  id text primary key,
  jenis text not null check (jenis in ('ibadah','suluk','sosial','nazhafah','tanbih')),
  predikat text check (predikat in ('A','B','C','D','E')),
  teks_ar text not null default '',
  teks_id text not null default '',
  updated_at timestamptz not null default now()
);

-- 2) TABEL NILAI (per semester, mis. '2026/2027-1') ---------------------
create table if not exists public.nilai (
  semester text not null,
  santri_id text not null references public.santri(id) on delete cascade on update cascade,
  mapel_id text not null references public.mapel(id) on delete cascade on update cascade,
  ulum numeric(5,2) check (ulum between 0 and 100),
  maharah numeric(5,2) check (maharah between 0 and 100),
  updated_at timestamptz not null default now(),
  updated_by text default (auth.jwt() ->> 'email'),
  primary key (semester, santri_id, mapel_id)
);

create table if not exists public.rapor (
  semester text not null,
  santri_id text not null references public.santri(id) on delete cascade on update cascade,
  sakit int not null default 0 check (sakit >= 0),
  izin int not null default 0 check (izin >= 0),
  alpa int not null default 0 check (alpa >= 0),
  ibadah int check (ibadah between 0 and 100),
  suluk int check (suluk between 0 and 100),
  sosial int check (sosial between 0 and 100),
  nazhafah int check (nazhafah between 0 and 100),
  deskripsi jsonb not null default '{}'::jsonb,   -- {ibadah:{ar,id}, ...} hanya bila diubah dari bank kalimat
  tanbih_ar text,
  tanbih_id text,
  updated_at timestamptz not null default now(),
  updated_by text default (auth.jwt() ->> 'email'),
  primary key (semester, santri_id)
);

-- raport yang sudah diterbitkan (per kelas). Selama baris ini ada, nilai kelas itu terkunci.
create table if not exists public.terbit (
  semester text not null,
  kelas_id text not null references public.kelas(id) on delete cascade on update cascade,
  diterbitkan_at timestamptz not null default now(),
  diterbitkan_oleh text default (auth.jwt() ->> 'email'),
  versi int not null default 1,
  snapshot jsonb not null,          -- salinan lengkap isi raport seluruh santri kelas saat diterbitkan
  primary key (semester, kelas_id)
);

-- riwayat penerbitan (tidak pernah dihapus)
create table if not exists public.terbit_log (
  id bigint generated always as identity primary key,
  semester text not null,
  kelas_id text not null,
  aksi text not null check (aksi in ('terbit','buka')),
  versi int,
  waktu timestamptz not null default now(),
  oleh text default (auth.jwt() ->> 'email')
);

-- 3) STEMPEL WAKTU OTOMATIS ----------------------------------------------
create or replace function public.set_updated_at() returns trigger language plpgsql as $$
begin
  new.updated_at = now();
  if to_jsonb(new) ? 'updated_by' then new.updated_by = auth.jwt() ->> 'email'; end if;
  return new;
end $$;

do $$ declare t text; begin
  foreach t in array array['pengaturan','guru','kelas','mapel','kelas_mapel','santri','bank_kalimat','nilai','rapor'] loop
    execute format('drop trigger if exists trg_%1$s_upd on public.%1$s', t);
    execute format('create trigger trg_%1$s_upd before update on public.%1$s for each row execute function public.set_updated_at()', t);
  end loop;
end $$;

-- catat riwayat terbit / buka kunci
create or replace function public.log_terbit() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'DELETE' then
    insert into public.terbit_log(semester, kelas_id, aksi, versi) values (old.semester, old.kelas_id, 'buka', old.versi);
    return old;
  end if;
  insert into public.terbit_log(semester, kelas_id, aksi, versi) values (new.semester, new.kelas_id, 'terbit', new.versi);
  return new;
end $$;
drop trigger if exists trg_terbit_log on public.terbit;
create trigger trg_terbit_log after insert or update or delete on public.terbit for each row execute function public.log_terbit();

-- 4) PERAN & ATURAN AKSES (Row Level Security) ----------------------------
-- app_metadata akun:  {"role":"admin"} = Bagian Pengajaran
--                     {"role":"wali","kelas":"2Pa"} = Wali Kelas 2 Putra
--                     {"role":"pembaca"} = Pimpinan (lihat saja)
create or replace function public.app_role() returns text language sql stable as $$
  select coalesce(auth.jwt() -> 'app_metadata' ->> 'role', '') $$;
create or replace function public.app_kelas() returns text language sql stable as $$
  select coalesce(auth.jwt() -> 'app_metadata' ->> 'kelas', '') $$;
create or replace function public.is_admin() returns boolean language sql stable as $$
  select public.app_role() = 'admin' $$;
create or replace function public.can_read() returns boolean language sql stable as $$
  select public.app_role() in ('admin','wali','pembaca') $$;

-- kelas seorang santri (security definer agar tidak terhalang RLS tabel santri)
create or replace function public.kelas_santri(sid text) returns text language sql stable security definer set search_path = public as $$
  select kelas_id from public.santri where id = sid $$;
-- apakah raport kelas sudah terbit (terkunci) pada semester tsb
create or replace function public.terkunci(sem text, kid text) returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.terbit where semester = sem and kelas_id = kid) $$;
-- boleh membaca data milik kelas tertentu
create or replace function public.boleh_baca_kelas(kid text) returns boolean language sql stable as $$
  select public.app_role() in ('admin','pembaca') or (public.app_role() = 'wali' and public.app_kelas() = kid) $$;
-- boleh menulis data kelas tertentu (bukan pembaca)
create or replace function public.boleh_tulis_kelas(kid text) returns boolean language sql stable as $$
  select public.app_role() = 'admin' or (public.app_role() = 'wali' and public.app_kelas() = kid) $$;

do $$ declare t text; begin
  foreach t in array array['pengaturan','guru','kelas','mapel','kelas_mapel','santri','bank_kalimat','nilai','rapor','terbit','terbit_log'] loop
    execute format('alter table public.%I enable row level security', t);
  end loop;
end $$;

-- tabel induk: semua akun boleh baca, hanya admin yang boleh ubah
do $$ declare t text; begin
  foreach t in array array['pengaturan','guru','kelas','mapel','bank_kalimat'] loop
    execute format('drop policy if exists %1$s_baca on public.%1$s', t);
    execute format('create policy %1$s_baca on public.%1$s for select to authenticated using (public.can_read())', t);
    execute format('drop policy if exists %1$s_tulis on public.%1$s', t);
    execute format('create policy %1$s_tulis on public.%1$s for all to authenticated using (public.is_admin()) with check (public.is_admin())', t);
  end loop;
end $$;

-- mapel per kelas: semua boleh baca; admin ubah semua; wali hanya boleh mengubah kelasnya (mis. menyalakan kolom Maharah)
drop policy if exists kelas_mapel_baca on public.kelas_mapel;
create policy kelas_mapel_baca on public.kelas_mapel for select to authenticated using (public.can_read());
drop policy if exists kelas_mapel_tulis on public.kelas_mapel;
create policy kelas_mapel_tulis on public.kelas_mapel for all to authenticated using (public.is_admin()) with check (public.is_admin());
drop policy if exists kelas_mapel_wali on public.kelas_mapel;
-- pengaturan Maharah per mapel hanya diubah Bagian Pengajaran (keputusan 11 Des 2026)
create policy kelas_mapel_wali on public.kelas_mapel for update to authenticated
  using (public.is_admin()) with check (public.is_admin());

-- santri: wali hanya melihat kelasnya; hanya admin yang mengubah data santri
drop policy if exists santri_baca on public.santri;
create policy santri_baca on public.santri for select to authenticated using (public.boleh_baca_kelas(kelas_id));
drop policy if exists santri_tulis on public.santri;
create policy santri_tulis on public.santri for all to authenticated using (public.is_admin()) with check (public.is_admin());

-- nilai & rapor: baca sesuai kelas; tulis oleh admin/wali kelasnya, dan hanya bila raport kelas belum terbit
do $$ declare t text; begin
  foreach t in array array['nilai','rapor'] loop
    execute format('drop policy if exists %1$s_baca on public.%1$s', t);
    execute format('create policy %1$s_baca on public.%1$s for select to authenticated using (public.boleh_baca_kelas(public.kelas_santri(santri_id)))', t);
    execute format('drop policy if exists %1$s_tulis on public.%1$s', t);
    execute format($p$create policy %1$s_tulis on public.%1$s for all to authenticated
      using (public.boleh_tulis_kelas(public.kelas_santri(santri_id)) and not public.terkunci(semester, public.kelas_santri(santri_id)))
      with check (public.boleh_tulis_kelas(public.kelas_santri(santri_id)) and not public.terkunci(semester, public.kelas_santri(santri_id)))$p$, t);
  end loop;
end $$;

-- terbit: baca sesuai kelas; terbitkan / buka kunci oleh admin atau wali kelasnya
drop policy if exists terbit_baca on public.terbit;
create policy terbit_baca on public.terbit for select to authenticated using (public.boleh_baca_kelas(kelas_id));
drop policy if exists terbit_tulis on public.terbit;
create policy terbit_tulis on public.terbit for all to authenticated
  using (public.boleh_tulis_kelas(kelas_id)) with check (public.boleh_tulis_kelas(kelas_id));
drop policy if exists terbit_log_baca on public.terbit_log;
create policy terbit_log_baca on public.terbit_log for select to authenticated using (public.boleh_baca_kelas(kelas_id));

-- 5) PIN AKUN: ganti PIN sendiri + atur ulang PIN akun lain (lihat patch-02.sql) ----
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

-- 6) HAK AKSES TABEL (baris tetap dibatasi RLS) ----------------------------
grant usage on schema public to authenticated;
grant select, insert, update, delete on public.pengaturan, public.guru, public.kelas, public.mapel, public.kelas_mapel,
  public.santri, public.bank_kalimat, public.nilai, public.rapor, public.terbit to authenticated;
grant select on public.terbit_log to authenticated;
grant usage, select on all sequences in schema public to authenticated;
-- tidak dipakai aplikasi; TRUNCATE juga melewati RLS
revoke truncate, trigger, references on all tables in schema public from authenticated, anon;

-- 7) LOG AKTIVITAS (isi sama dengan patch-04.sql) ---------------------------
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
                       when 'kelas' then 'Data kelas diubah' when 'mapel' then 'Katalog mapel diubah' when 'kelompok' then 'Data kamar/halaqah diubah' else 'Bank kalimat diubah' end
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

-- 8) RAPORT KEPESANTRENAN (isi sama dengan patch-06.sql) =====================
-- 1) KELOMPOK -----------------------------------------------------------
create table if not exists public.kelompok (
  id text primary key,
  jenis text not null check (jenis in ('kamar','halaqah')),
  nama text not null,
  pp text not null check (pp in ('Pa','Pi')),
  guru_kode text references public.guru(kode) on update cascade on delete set null,
  urutan int not null default 0,
  updated_at timestamptz not null default now()
);

-- 2) KOLOM SANTRI ---------------------------------------------------------
alter table public.santri add column if not exists kamar_id text, add column if not exists halaqah_id text, add column if not exists mi jsonb;
do $$ begin
  if not exists (select 1 from pg_constraint where conname = 'santri_kamar_fk') then
    alter table public.santri add constraint santri_kamar_fk foreign key (kamar_id) references public.kelompok(id) on update cascade on delete set null;
  end if;
  if not exists (select 1 from pg_constraint where conname = 'santri_halaqah_fk') then
    alter table public.santri add constraint santri_halaqah_fk foreign key (halaqah_id) references public.kelompok(id) on update cascade on delete set null;
  end if;
end $$;

-- 3) NILAI & TERBIT KEPESANTRENAN -------------------------------------------
-- bagian: muhadloroh (Bagian Bahasa) | pramuka, olahraga, kesenian (Bagian Ekstrakurikuler)
--         kebersihan, kejujuran, disiplin, ibadah, pembiasaan (musyrif kamar) | baca_quran, hafalan (muhaffidh)
--         organisasi (wali kelas 5), project, praktik (wali kelas)
-- isi: {"a1":"B","a2":"A",...} — kunci per butir sesuai definisi di aplikasi; nilai A/B/C/D atau teks pendek
create table if not exists public.nilai_pesantren (
  semester text not null,
  santri_id text not null references public.santri(id) on delete cascade on update cascade,
  bagian text not null check (bagian in ('muhadloroh','pramuka','olahraga','kesenian','kebersihan','kejujuran','disiplin',
                                         'ibadah','pembiasaan','baca_quran','hafalan','organisasi','project','praktik')),
  isi jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now(),
  updated_by text default (auth.jwt() ->> 'email'),
  primary key (semester, santri_id, bagian)
);
create table if not exists public.terbit_pesantren (
  semester text not null,
  kelas_id text not null references public.kelas(id) on delete cascade on update cascade,
  diterbitkan_at timestamptz not null default now(),
  diterbitkan_oleh text default (auth.jwt() ->> 'email'),
  versi int not null default 1,
  snapshot jsonb not null,
  primary key (semester, kelas_id)
);
alter table public.terbit_log add column if not exists jenis text not null default 'akademik';

do $$ declare t text; begin
  foreach t in array array['kelompok','nilai_pesantren'] loop
    if not exists (select 1 from pg_trigger where tgname = 'trg_' || t || '_upd') then
      execute format('create trigger trg_%1$s_upd before update on public.%1$s for each row execute function public.set_updated_at()', t);
    end if;
  end loop;
end $$;

-- 4) PERAN & ATURAN AKSES -----------------------------------------------------
-- app_metadata:  {"role":"bagian","bagian":"bahasa"|"ekskul"}
--                {"role":"musyrif","kelompok":"<id kamar>"}   {"role":"muhaffidh","kelompok":"<id halaqah>"}
create or replace function public.app_bagian() returns text language sql stable as $$
  select coalesce(auth.jwt() -> 'app_metadata' ->> 'bagian', '') $$;
create or replace function public.app_kelompok() returns text language sql stable as $$
  select coalesce(auth.jwt() -> 'app_metadata' ->> 'kelompok', '') $$;
create or replace function public.is_pengisi() returns boolean language sql stable as $$
  select public.app_role() in ('bagian','musyrif','muhaffidh') $$;
create or replace function public.can_read() returns boolean language sql stable as $$
  select public.app_role() in ('admin','wali','pembaca','bagian','musyrif','muhaffidh') $$;
create or replace function public.terkunci_pesantren(sem text, kid text) returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.terbit_pesantren where semester = sem and kelas_id = kid) $$;
-- siapa boleh mengisi bagian tertentu untuk santri tertentu
create or replace function public.boleh_isi_pesantren(b text, sid text) returns boolean language sql stable security definer set search_path = public as $$
  select case public.app_role()
    when 'admin' then true
    when 'wali' then b in ('organisasi','project','praktik') and public.kelas_santri(sid) = public.app_kelas()
    when 'bagian' then (public.app_bagian() = 'bahasa' and b = 'muhadloroh')
                    or (public.app_bagian() = 'ekskul' and b in ('pramuka','olahraga','kesenian'))
    when 'musyrif' then b in ('kebersihan','kejujuran','disiplin','ibadah','pembiasaan')
                    and exists (select 1 from public.santri where id = sid and kamar_id = public.app_kelompok())
    when 'muhaffidh' then b in ('baca_quran','hafalan')
                    and exists (select 1 from public.santri where id = sid and halaqah_id = public.app_kelompok())
    else false end $$;

alter table public.kelompok enable row level security;
alter table public.nilai_pesantren enable row level security;
alter table public.terbit_pesantren enable row level security;

do $$ begin
  -- kelompok: semua akun baca, admin ubah
  if not exists (select 1 from pg_policies where tablename = 'kelompok' and policyname = 'kelompok_baca') then
    create policy kelompok_baca on public.kelompok for select to authenticated using (public.can_read());
    create policy kelompok_tulis on public.kelompok for all to authenticated using (public.is_admin()) with check (public.is_admin());
  end if;
  -- nilai kepesantrenan
  if not exists (select 1 from pg_policies where tablename = 'nilai_pesantren' and policyname = 'nilai_pesantren_baca') then
    create policy nilai_pesantren_baca on public.nilai_pesantren for select to authenticated
      using (public.is_pengisi() or public.boleh_baca_kelas(public.kelas_santri(santri_id)));
    create policy nilai_pesantren_tulis on public.nilai_pesantren for all to authenticated
      using (public.boleh_isi_pesantren(bagian, santri_id) and not public.terkunci_pesantren(semester, public.kelas_santri(santri_id)))
      with check (public.boleh_isi_pesantren(bagian, santri_id) and not public.terkunci_pesantren(semester, public.kelas_santri(santri_id)));
  end if;
  -- terbit kepesantrenan: baca sesuai kelas (pengisi boleh melihat status kunci); terbit / buka kunci oleh admin atau wali kelasnya
  if not exists (select 1 from pg_policies where tablename = 'terbit_pesantren' and policyname = 'terbit_pesantren_baca') then
    create policy terbit_pesantren_baca on public.terbit_pesantren for select to authenticated
      using (public.is_pengisi() or public.boleh_baca_kelas(kelas_id));
    create policy terbit_pesantren_tulis on public.terbit_pesantren for all to authenticated
      using (public.boleh_tulis_kelas(kelas_id)) with check (public.boleh_tulis_kelas(kelas_id));
  end if;
end $$;
-- santri: pengisi kepesantrenan boleh membaca daftar santri (mengubah tetap hanya admin)
alter policy santri_baca on public.santri using (public.boleh_baca_kelas(kelas_id) or public.is_pengisi());
-- log: pengisi kepesantrenan melihat riwayat miliknya sendiri
alter policy log_baca on public.log_aktivitas
  using (public.is_admin() or (public.app_role() = 'wali' and kelas_id = public.app_kelas())
         or (public.is_pengisi() and email = auth.jwt() ->> 'email'));

grant select, insert, update, delete on public.kelompok, public.nilai_pesantren, public.terbit_pesantren to authenticated;
revoke truncate, trigger, references on public.kelompok, public.nilai_pesantren, public.terbit_pesantren from authenticated, anon;

-- 5) LOG AKTIVITAS -------------------------------------------------------------
create or replace function public.nama_bagian(b text) returns text language sql immutable as $$
  select case b when 'muhadloroh' then 'Muhadloroh' when 'pramuka' then 'Pramuka' when 'olahraga' then 'Olahraga'
    when 'kesenian' then 'Kesenian' when 'kebersihan' then 'Kebersihan & Kerapihan' when 'kejujuran' then 'Kejujuran'
    when 'disiplin' then 'Disiplin & Tanggung Jawab' when 'ibadah' then 'Ibadah' when 'pembiasaan' then 'Pembiasaan Baik'
    when 'baca_quran' then 'Membaca Al-Qur''an' when 'hafalan' then 'Menghafal Al-Qur''an' when 'organisasi' then 'Keorganisasian'
    when 'project' then 'Project Work' when 'praktik' then 'Kegiatan Praktik' else b end $$;
create or replace function public.log_nilai_pesantren() returns trigger language plpgsql security definer set search_path = public as $$
declare r record; nm text;
begin
  r := case when tg_op = 'DELETE' then old else new end;
  if tg_op = 'UPDATE' and old.isi is not distinct from new.isi then return null; end if;
  select nama into nm from public.santri where id = r.santri_id;
  perform public.catat(case tg_op when 'DELETE' then 'Nilai kepesantrenan dihapus' else 'Nilai kepesantrenan diubah' end,
                       public.nama_bagian(r.bagian) || ' · ' || coalesce(nm, r.santri_id), public.kelas_santri(r.santri_id));
  return null;
end $$;
create or replace trigger trg_log_nilai_pesantren after insert or update or delete on public.nilai_pesantren for each row execute function public.log_nilai_pesantren();

create or replace function public.log_terbit_pesantren() returns trigger language plpgsql security definer set search_path = public as $$
declare nk text;
begin
  select nama into nk from public.kelas where id = coalesce(new.kelas_id, old.kelas_id);
  if tg_op = 'DELETE' then
    insert into public.terbit_log(semester, kelas_id, aksi, versi, jenis) values (old.semester, old.kelas_id, 'buka', old.versi, 'pesantren');
    perform public.catat('Kunci raport kepesantrenan dibuka', nk || ' (versi ' || old.versi || ')', old.kelas_id);
  else
    insert into public.terbit_log(semester, kelas_id, aksi, versi, jenis) values (new.semester, new.kelas_id, 'terbit', new.versi, 'pesantren');
    perform public.catat('Raport kepesantrenan diterbitkan', nk || ' (versi ' || new.versi || ')', new.kelas_id);
  end if;
  return null;
end $$;
create or replace trigger trg_log_terbit_pesantren after insert or update or delete on public.terbit_pesantren for each row execute function public.log_terbit_pesantren();
create or replace trigger trg_log_kelompok after insert or update or delete on public.kelompok for each row execute function public.log_induk();

-- log_induk: tambahan nama tabel kelompok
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
                       when 'kelas' then 'Data kelas diubah' when 'mapel' then 'Katalog mapel diubah' when 'kelompok' then 'Data kamar/halaqah diubah' else 'Bank kalimat diubah' end
      || case tg_op when 'INSERT' then ' (baru)' when 'DELETE' then ' (dihapus)' else '' end,
    case when tg_table_name = 'pengaturan' then kolom else nama || case when tg_op = 'UPDATE' then ': ' || kolom else '' end end, kid);
  return null;
end $$;

-- 9) PATCH-07: akun per guru, permintaan ganti PIN (isi sama dengan patch-07.sql, tanpa data & migrasi akun) =====
-- 2) AKUN PER GURU ------------------------------------------------------------------
-- app_metadata musyrif/muhaffidh: {"role":"musyrif","guru":"NA"} — akses = semua santri di kamar/halaqah yang dipegang guru itu
create or replace function public.app_guru() returns text language sql stable as $$
  select coalesce(auth.jwt() -> 'app_metadata' ->> 'guru', '') $$;
create or replace function public.boleh_isi_pesantren(b text, sid text) returns boolean language sql stable security definer set search_path = public as $$
  select case public.app_role()
    when 'admin' then true
    when 'wali' then b in ('organisasi','project','praktik') and public.kelas_santri(sid) = public.app_kelas()
    when 'bagian' then (public.app_bagian() = 'bahasa' and b = 'muhadloroh')
                    or (public.app_bagian() = 'ekskul' and b in ('pramuka','olahraga'))
    when 'musyrif' then b in ('kebersihan','kejujuran','disiplin','ibadah','pembiasaan')
                    and exists (select 1 from public.santri s join public.kelompok k on k.id = s.kamar_id
                                where s.id = sid and k.guru_kode = public.app_guru())
    when 'muhaffidh' then b in ('baca_quran','hafalan')
                    and exists (select 1 from public.santri s join public.kelompok k on k.id = s.halaqah_id
                                where s.id = sid and k.guru_kode = public.app_guru())
    else false end $$;
create or replace function public.nama_bagian(b text) returns text language sql immutable as $$
  select case b when 'muhadloroh' then 'Muhadloroh' when 'pramuka' then 'Pramuka' when 'olahraga' then 'Olahraga'
    when 'kesenian' then 'Kesenian' when 'kebersihan' then 'Kebersihan & Kerapihan' when 'kejujuran' then 'Kejujuran'
    when 'disiplin' then 'Disiplin & Tanggung Jawab' when 'ibadah' then 'Ibadah' when 'pembiasaan' then 'Pembiasaan Baik'
    when 'baca_quran' then 'Bacaan Al-Qur''an' when 'hafalan' then 'Hafalan Al-Qur''an' when 'organisasi' then 'Keorganisasian'
    when 'project' then 'Project Work' when 'praktik' then 'Kegiatan Praktik' else b end $$;


-- 3) PERMINTAAN GANTI PIN ---------------------------------------------------------
-- Pemilik akun yang lupa PIN menekan "Lupa PIN?" di halaman masuk; Bagian Pengajaran memprosesnya di Pengaturan.
create table if not exists public.permintaan_pin (
  id bigint generated always as identity primary key,
  email text not null,
  catatan text,
  dibuat_at timestamptz not null default now(),
  status text not null default 'menunggu' check (status in ('menunggu','selesai','ditolak')),
  diproses_oleh text,
  diproses_at timestamptz
);
alter table public.permintaan_pin enable row level security;
do $$ begin
  if not exists (select 1 from pg_policies where tablename = 'permintaan_pin' and policyname = 'permintaan_pin_admin') then
    create policy permintaan_pin_admin on public.permintaan_pin for select to authenticated using (public.is_admin());
    create policy permintaan_pin_tolak on public.permintaan_pin for update to authenticated using (public.is_admin()) with check (public.is_admin());
  end if;
end $$;
revoke all on public.permintaan_pin from anon, authenticated;
grant select, update (status, diproses_oleh, diproses_at) on public.permintaan_pin to authenticated;

-- dipanggil tanpa login dari halaman masuk
create or replace function public.minta_pin(p_email text, p_catatan text default null)
returns text language plpgsql security definer set search_path = public, auth as $$
begin
  if p_email !~ '^[a-z0-9.]+@ptqamsa\.id$' or not exists (select 1 from auth.users where email = p_email and banned_until is null)
    then raise exception 'Akun tidak dikenal.'; end if;
  if exists (select 1 from public.permintaan_pin where email = p_email and status = 'menunggu') then return 'sudah'; end if;
  if (select count(*) from public.permintaan_pin where dibuat_at > now() - interval '1 day') >= 40
    then raise exception 'Terlalu banyak permintaan hari ini. Hubungi Bagian Pengajaran secara langsung.'; end if;
  insert into public.permintaan_pin (email, catatan) values (p_email, left(nullif(trim(p_catatan), ''), 200));
  insert into public.log_aktivitas (email, peran, kelas_id, aksi, detail)
  values (p_email, 'tamu', null, 'Meminta atur ulang PIN', left(nullif(trim(p_catatan), ''), 200));
  return 'ok';
end $$;
revoke all on function public.minta_pin(text, text) from public;
grant execute on function public.minta_pin(text, text) to anon, authenticated;

-- atur ulang PIN akun lain: hanya Bagian Pengajaran, hanya bila ada permintaan dari pemilik akun
create or replace function public.cek_permintaan_pin(target_email text) returns void language plpgsql security definer set search_path = public, auth as $$
begin
  if coalesce(auth.jwt() -> 'app_metadata' ->> 'role', '') <> 'admin' then raise exception 'Hanya Bagian Pengajaran yang boleh mengatur ulang PIN akun lain.'; end if;
  if target_email = auth.jwt() ->> 'email' then raise exception 'Untuk akun sendiri gunakan "Ganti PIN saya".'; end if;
  if target_email !~ '^[a-z0-9.]+@ptqamsa\.id$' or not exists (select 1 from auth.users where email = target_email) then raise exception 'Akun tidak dikenal.'; end if;
  if not exists (select 1 from public.permintaan_pin where email = target_email and status = 'menunggu')
    then raise exception 'Belum ada permintaan dari pemilik akun ini. Minta pemilik akun menekan "Lupa PIN?" di halaman masuk.'; end if;
end $$;
revoke all on function public.cek_permintaan_pin(text) from public, anon, authenticated;

create or replace function public.set_pin(target_email text, pin_baru text)
returns text language plpgsql security definer set search_path = public, auth, extensions as $$
declare tid uuid; kid text;
begin
  perform public.cek_permintaan_pin(target_email);
  if pin_baru !~ '^[0-9]{6}$' then raise exception 'PIN harus tepat 6 angka.'; end if;
  if pin_baru = 'PIN-AWAL' then raise exception 'Untuk PIN awal gunakan tombol "Kembalikan ke PIN awal".'; end if;
  select id, raw_app_meta_data ->> 'kelas' into tid, kid from auth.users where email = target_email;
  if exists (select 1 from auth.users u where u.id <> tid and u.email like '%@ptqamsa.id'
             and u.encrypted_password = extensions.crypt(pin_baru, u.encrypted_password)) then
    raise exception 'PIN ini sudah dipakai akun lain. Pilih PIN yang berbeda.';
  end if;
  update auth.users set encrypted_password = extensions.crypt(pin_baru, extensions.gen_salt('bf')),
         raw_app_meta_data = coalesce(raw_app_meta_data, '{}'::jsonb) || '{"wajib_ganti_pin":true}'::jsonb, updated_at = now()
   where id = tid;   -- PIN sementara diketahui Bagian Pengajaran: pemilik wajib menggantinya saat masuk
  update public.permintaan_pin set status = 'selesai', diproses_oleh = auth.jwt() ->> 'email', diproses_at = now()
   where email = target_email and status = 'menunggu';
  perform public.catat('PIN ditetapkan oleh Bagian Pengajaran (atas permintaan)', target_email, kid);
  return 'ok';
end $$;
create or replace function public.reset_pin(target_email text)
returns text language plpgsql security definer set search_path = public, auth, extensions as $$
declare kid text;
begin
  perform public.cek_permintaan_pin(target_email);
  update auth.users set encrypted_password = extensions.crypt('PIN-AWAL', extensions.gen_salt('bf')),
         raw_app_meta_data = coalesce(raw_app_meta_data, '{}'::jsonb) || '{"wajib_ganti_pin":true}'::jsonb, updated_at = now()
   where email = target_email returning raw_app_meta_data ->> 'kelas' into kid;
  update public.permintaan_pin set status = 'selesai', diproses_oleh = auth.jwt() ->> 'email', diproses_at = now()
   where email = target_email and status = 'menunggu';
  perform public.catat('PIN dikembalikan ke PIN awal (atas permintaan)', target_email, kid);
  return 'ok';
end $$;
revoke all on function public.set_pin(text, text) from public, anon;
grant execute on function public.set_pin(text, text) to authenticated;
revoke all on function public.reset_pin(text) from public, anon;
grant execute on function public.reset_pin(text) to authenticated;

-- 4) KESENIAN DIHAPUS dari raport kepesantrenan (belum ada di pesantren) --------------
delete from public.nilai_pesantren where bagian = 'kesenian';

-- =====================================================================
-- 10) PATCH-08 — lihat patch-08.sql (PIN sama boleh untuk akun milik guru yang sama)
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

-- =====================================================================
-- 11) PATCH-09 — santri.hafalan (capaian hafalan terakhir; data per santri ada di seed.sql / patch-09-hafalan.sql)
alter table public.santri add column if not exists hafalan jsonb;

-- 12) PATCH-10 — Catatan Pelanggaran (diinput wali kelas)
alter table public.nilai_pesantren drop constraint if exists nilai_pesantren_bagian_check;
alter table public.nilai_pesantren add constraint nilai_pesantren_bagian_check check (bagian in
  ('muhadloroh','pramuka','olahraga','kesenian','kebersihan','kejujuran','disiplin','ibadah','pembiasaan',
   'baca_quran','hafalan','organisasi','project','praktik','pelanggaran'));

create or replace function public.boleh_isi_pesantren(b text, sid text)
returns boolean language sql stable security definer set search_path = public as $$
  select case public.app_role()
    when 'admin' then true
    when 'wali' then b in ('organisasi','project','praktik','pelanggaran') and public.kelas_santri(sid) = public.app_kelas()
    when 'bagian' then (public.app_bagian() = 'bahasa' and b = 'muhadloroh')
                    or (public.app_bagian() = 'ekskul' and b in ('pramuka','olahraga'))
    when 'musyrif' then b in ('kebersihan','kejujuran','disiplin','ibadah','pembiasaan')
                    and exists (select 1 from public.santri s join public.kelompok k on k.id = s.kamar_id
                                where s.id = sid and k.guru_kode = public.app_guru())
    when 'muhaffidh' then b in ('baca_quran','hafalan')
                    and exists (select 1 from public.santri s join public.kelompok k on k.id = s.halaqah_id
                                where s.id = sid and k.guru_kode = public.app_guru())
    else false end $$;

create or replace function public.nama_bagian(b text)
returns text language sql immutable as $$
  select case b when 'muhadloroh' then 'Muhadloroh' when 'pramuka' then 'Pramuka' when 'olahraga' then 'Olahraga'
    when 'kesenian' then 'Kesenian' when 'kebersihan' then 'Kebersihan & Kerapihan' when 'kejujuran' then 'Kejujuran'
    when 'disiplin' then 'Disiplin & Tanggung Jawab' when 'ibadah' then 'Ibadah' when 'pembiasaan' then 'Pembiasaan Baik'
    when 'baca_quran' then 'Bacaan Al-Qur''an' when 'hafalan' then 'Hafalan Al-Qur''an' when 'organisasi' then 'Keorganisasian'
    when 'project' then 'Project Work' when 'praktik' then 'Kegiatan Praktik' when 'pelanggaran' then 'Catatan Pelanggaran' else b end $$;
