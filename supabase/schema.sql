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
create policy kelas_mapel_wali on public.kelas_mapel for update to authenticated
  using (public.app_role() = 'wali' and kelas_id = public.app_kelas())
  with check (public.app_role() = 'wali' and kelas_id = public.app_kelas());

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
