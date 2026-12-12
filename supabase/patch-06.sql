-- =====================================================================
-- PATCH 06 (12 Des 2026) — RAPORT KEPESANTRENAN (non-akademik)
-- Jalankan di SQL Editor SETELAH patch-01 s.d. patch-05. Aman diulang.
-- Isi:
--   1) tabel kelompok (kamar musyrif = Wali Asuh, halaqah tasmi = muhaffidh)
--   2) kolom santri: kamar_id, halaqah_id, mi (hasil tes Multiple Intelligence)
--   3) tabel nilai_pesantren (predikat A–D per bagian) & terbit_pesantren (kunci + arsip)
--   4) peran baru: bagian (bahasa / ekskul), musyrif (per kamar), muhaffidh (per halaqah)
--   5) log aktivitas untuk nilai kepesantrenan
--   6) data: kamar, halaqah, MI, NIK guru, nama Arab Ny. Siti Maemunah; NISN & NIK santri dikosongkan
-- =====================================================================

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

-- 6) DATA ---------------------------------------------------------------------
update public.guru set nik = '2122.23.11.20.1.009' where kode = 'BN';
update public.guru set nik = '2627.06.06.26.1.007' where kode = 'RV';
update public.guru set nama_ar = 'نياي سيتي ميمونة' where kode = 'SM' and nama_ar is null;
insert into public.kelompok (id, jenis, nama, pp, guru_kode, urutan) values
  ('ibnusina', 'kamar', 'Ibnu Sina (santri baru)', 'Pa', 'AF', 1),
  ('ibnurusydi', 'kamar', 'Ibnu Rusydi', 'Pa', 'IL', 2),
  ('ibnubatutah', 'kamar', 'Ibnu Batutah', 'Pa', 'AZ', 3),
  ('kamar1pi', 'kamar', 'Kamar 1 (lantai bawah)', 'Pi', 'NA', 4),
  ('kamar2pi', 'kamar', 'Kamar 2 (aula sholat 1)', 'Pi', 'RV', 5),
  ('kamar3pi', 'kamar', 'Kamar 3 (aula sholat 2)', 'Pi', 'AH', 6),
  ('tasmi-bn', 'halaqah', 'Halaqah Ust. Hasbi', 'Pa', 'BN', 11),
  ('tasmi-ri', 'halaqah', 'Halaqah Ust. Raihan Ibnu Rusydi', 'Pa', 'RI', 12),
  ('tasmi-az', 'halaqah', 'Halaqah Ust. Azmi Najat Daraini', 'Pa', 'AZ', 13),
  ('tasmi-aa', 'halaqah', 'Halaqah Ust. Achmad Alfarisi', 'Pa', 'AA', 14),
  ('tasmi-il', 'halaqah', 'Halaqah Ust. Ilham Kurniawan', 'Pa', 'IL', 15),
  ('tasmi-af', 'halaqah', 'Halaqah Ust. Arif Ainul Yaqin', 'Pa', 'AF', 16),
  ('tasmi-im', 'halaqah', 'Halaqah Ust. Ihsan Mujahidin', 'Pa', 'IM', 17)
on conflict (id) do nothing;
alter table public.santri disable trigger trg_log_santri;   -- pembaruan massal tidak dicatat satu per satu
update public.santri set nisn = null, nik = null;   -- NISN & NIK santri tidak dipakai (cukup NIS)
update public.santri set kamar_id = coalesce(kamar_id, 'ibnusina'), halaqah_id = coalesce(halaqah_id, 'tasmi-im'), mi = coalesce(mi, '{"tahun": 2026, "top": [["Logika", 11], ["Visual", 10], ["Musikal", 10]]}'::jsonb) where id = 'zvh5zsq';
update public.santri set kamar_id = coalesce(kamar_id, 'ibnusina'), halaqah_id = coalesce(halaqah_id, 'tasmi-im'), mi = coalesce(mi, '{"tahun": 2026, "top": [["Musikal", 12], ["Interpersonal", 12], ["Linguistik", 11]]}'::jsonb) where id = 'sgemcuw';
update public.santri set kamar_id = coalesce(kamar_id, 'ibnusina'), halaqah_id = coalesce(halaqah_id, 'tasmi-af'), mi = coalesce(mi, '{"tahun": 2026, "top": [["Interpersonal", 10], ["Intrapersonal", 10], ["Kinestetik", 9]]}'::jsonb) where id = 'mecz7nw';
update public.santri set kamar_id = coalesce(kamar_id, 'ibnusina'), halaqah_id = coalesce(halaqah_id, 'tasmi-im'), mi = coalesce(mi, '{"tahun": 2026, "top": [["Visual", 9], ["Interpersonal", 9], ["Intrapersonal", 9]]}'::jsonb) where id = 'bcwpx24';
update public.santri set kamar_id = coalesce(kamar_id, 'ibnusina'), halaqah_id = coalesce(halaqah_id, 'tasmi-il'), mi = coalesce(mi, '{"tahun": 2026, "top": [["Visual", 9], ["Interpersonal", 9], ["Intrapersonal", 9]]}'::jsonb) where id = 'ek5s40q';
update public.santri set kamar_id = coalesce(kamar_id, 'ibnusina'), halaqah_id = coalesce(halaqah_id, 'tasmi-il'), mi = coalesce(mi, '{"tahun": 2026, "top": [["Linguistik", 11], ["Intrapersonal", 10], ["Visual", 9]]}'::jsonb) where id = '5yae964';
update public.santri set kamar_id = coalesce(kamar_id, 'ibnusina'), halaqah_id = coalesce(halaqah_id, 'tasmi-af'), mi = coalesce(mi, '{"tahun": 2026, "top": [["Kinestetik", 11], ["Intrapersonal", 11], ["Interpersonal", 10]]}'::jsonb) where id = 'wce75us';
update public.santri set kamar_id = coalesce(kamar_id, 'ibnusina'), halaqah_id = coalesce(halaqah_id, 'tasmi-il'), mi = coalesce(mi, '{"tahun": 2026, "top": [["Logika", 11], ["Interpersonal", 10], ["Linguistik", 8]]}'::jsonb) where id = '26eyz3u';
update public.santri set kamar_id = coalesce(kamar_id, 'ibnusina'), halaqah_id = coalesce(halaqah_id, 'tasmi-il'), mi = coalesce(mi, '{"tahun": 2026, "top": [["Logika", 12], ["Interpersonal", 12], ["Visual", 10]]}'::jsonb) where id = 'f9sukc2';
update public.santri set kamar_id = coalesce(kamar_id, 'ibnusina'), halaqah_id = coalesce(halaqah_id, 'tasmi-il'), mi = coalesce(mi, '{"tahun": 2026, "top": [["Musikal", 12], ["Interpersonal", 12], ["Visual", 11]]}'::jsonb) where id = 'f6pxrh3';
update public.santri set kamar_id = coalesce(kamar_id, 'ibnusina'), halaqah_id = coalesce(halaqah_id, 'tasmi-il'), mi = coalesce(mi, '{"tahun": 2026, "top": [["Musikal", 12], ["Intrapersonal", 12], ["Logika", 9]]}'::jsonb) where id = '3pk4g6q';
update public.santri set kamar_id = coalesce(kamar_id, 'ibnusina'), halaqah_id = coalesce(halaqah_id, 'tasmi-af'), mi = coalesce(mi, '{"tahun": 2026, "top": [["Logika", 11], ["Interpersonal", 11], ["Linguistik", 10]]}'::jsonb) where id = 'i540mji';
update public.santri set kamar_id = coalesce(kamar_id, 'ibnusina'), halaqah_id = coalesce(halaqah_id, 'tasmi-af'), mi = coalesce(mi, '{"tahun": 2026, "top": [["Kinestetik", 11], ["Interpersonal", 11], ["Linguistik", 9]]}'::jsonb) where id = 'e4f2bdy';
update public.santri set kamar_id = coalesce(kamar_id, 'ibnusina'), halaqah_id = coalesce(halaqah_id, 'tasmi-af'), mi = coalesce(mi, '{"tahun": 2026, "top": [["Kinestetik", 10], ["Interpersonal", 10], ["Intrapersonal", 10]]}'::jsonb) where id = 'im355tf';
update public.santri set kamar_id = coalesce(kamar_id, 'ibnusina'), halaqah_id = coalesce(halaqah_id, 'tasmi-af'), mi = coalesce(mi, '{"tahun": 2026, "top": [["Visual", 10], ["Interpersonal", 10], ["Intrapersonal", 10]]}'::jsonb) where id = 'rt5o1so';
update public.santri set kamar_id = coalesce(kamar_id, 'ibnusina'), halaqah_id = coalesce(halaqah_id, 'tasmi-af'), mi = coalesce(mi, '{"tahun": 2026, "top": [["Kinestetik", 10], ["Interpersonal", 10], ["Linguistik", 9]]}'::jsonb) where id = 'r7c7mmr';
update public.santri set kamar_id = coalesce(kamar_id, 'ibnusina'), halaqah_id = coalesce(halaqah_id, 'tasmi-il'), mi = coalesce(mi, '{"tahun": 2026, "top": [["Kinestetik", 11], ["Logika", 9], ["Musikal", 9]]}'::jsonb) where id = 'ismgxwc';
update public.santri set kamar_id = coalesce(kamar_id, 'ibnusina'), halaqah_id = coalesce(halaqah_id, 'tasmi-im'), mi = coalesce(mi, '{"tahun": 2026, "top": [["Musikal", 12], ["Intrapersonal", 11], ["Logika", 10]]}'::jsonb) where id = 'ooew04h';
update public.santri set kamar_id = coalesce(kamar_id, 'ibnusina'), halaqah_id = coalesce(halaqah_id, 'tasmi-im'), mi = coalesce(mi, '{"tahun": 2026, "top": [["Musikal", 11], ["Interpersonal", 10], ["Logika", 9]]}'::jsonb) where id = '2cdosbh';
update public.santri set kamar_id = coalesce(kamar_id, 'ibnusina'), halaqah_id = coalesce(halaqah_id, 'tasmi-im'), mi = coalesce(mi, '{"tahun": 2026, "top": [["Interpersonal", 10], ["Logika", 9], ["Visual", 9]]}'::jsonb) where id = 'scjw29m';
update public.santri set kamar_id = coalesce(kamar_id, 'ibnusina'), halaqah_id = coalesce(halaqah_id, 'tasmi-im'), mi = coalesce(mi, '{"tahun": 2026, "top": [["Visual", 10], ["Linguistik", 9], ["Logika", 9]]}'::jsonb) where id = 'u39tgks';
update public.santri set kamar_id = coalesce(kamar_id, null), halaqah_id = coalesce(halaqah_id, 'tasmi-az'), mi = coalesce(mi, '{"tahun": 2026, "top": [["Logika", 9], ["Kinestetik", 9], ["Interpersonal", 9]]}'::jsonb) where id = 'dc1mcbl';
update public.santri set kamar_id = coalesce(kamar_id, null), halaqah_id = coalesce(halaqah_id, 'tasmi-bn'), mi = coalesce(mi, '{"tahun": 2026, "top": [["Kinestetik", 12], ["Intrapersonal", 12], ["Interpersonal", 11]]}'::jsonb) where id = 'xcwjebj';
update public.santri set kamar_id = coalesce(kamar_id, null), halaqah_id = coalesce(halaqah_id, 'tasmi-bn'), mi = coalesce(mi, '{"tahun": 2026, "top": [["Intrapersonal", 12], ["Kinestetik", 11], ["Interpersonal", 9]]}'::jsonb) where id = 'ple489n';
update public.santri set kamar_id = coalesce(kamar_id, null), halaqah_id = coalesce(halaqah_id, 'tasmi-az'), mi = coalesce(mi, '{"tahun": 2026, "top": [["Kinestetik", 11], ["Linguistik", 10], ["Musikal", 10]]}'::jsonb) where id = 'ug7yoi1';
update public.santri set kamar_id = coalesce(kamar_id, null), halaqah_id = coalesce(halaqah_id, 'tasmi-az'), mi = coalesce(mi, '{"tahun": 2026, "top": [["Logika", 11], ["Kinestetik", 9], ["Interpersonal", 9]]}'::jsonb) where id = 'n26n2bv';
update public.santri set kamar_id = coalesce(kamar_id, null), halaqah_id = coalesce(halaqah_id, 'tasmi-aa'), mi = coalesce(mi, '{"tahun": 2026, "top": [["Kinestetik", 12], ["Intrapersonal", 10], ["Logika", 9]]}'::jsonb) where id = 'bvzhu4g';
update public.santri set kamar_id = coalesce(kamar_id, null), halaqah_id = coalesce(halaqah_id, 'tasmi-aa'), mi = coalesce(mi, '{"tahun": 2026, "top": [["Kinestetik", 9], ["Interpersonal", 9], ["Visual", 8]]}'::jsonb) where id = 'bpp9cao';
update public.santri set kamar_id = coalesce(kamar_id, null), halaqah_id = coalesce(halaqah_id, 'tasmi-aa'), mi = coalesce(mi, '{"tahun": 2026, "top": [["Visual", 12], ["Linguistik", 9], ["Musikal", 8]]}'::jsonb) where id = 'd4zc1hk';
update public.santri set kamar_id = coalesce(kamar_id, null), halaqah_id = coalesce(halaqah_id, 'tasmi-aa'), mi = coalesce(mi, '{"tahun": 2026, "top": [["Interpersonal", 10], ["Musikal", 9], ["Intrapersonal", 8]]}'::jsonb) where id = 'hxqozjs';
update public.santri set kamar_id = coalesce(kamar_id, null), halaqah_id = coalesce(halaqah_id, 'tasmi-az'), mi = coalesce(mi, '{"tahun": 2026, "top": [["Visual", 7], ["Eksistensial", 7], ["Kinestetik", 6]]}'::jsonb) where id = '1rjz4wl';
update public.santri set kamar_id = coalesce(kamar_id, null), halaqah_id = coalesce(halaqah_id, 'tasmi-aa'), mi = coalesce(mi, '{"tahun": 2026, "top": [["Logika", 11], ["Interpersonal", 11], ["Kinestetik", 10]]}'::jsonb) where id = 'mla05n5';
update public.santri set kamar_id = coalesce(kamar_id, null), halaqah_id = coalesce(halaqah_id, 'tasmi-aa'), mi = coalesce(mi, '{"tahun": 2026, "top": [["Musikal", 10], ["Linguistik", 9], ["Visual", 9]]}'::jsonb) where id = 'cmjket0';
update public.santri set kamar_id = coalesce(kamar_id, null), halaqah_id = coalesce(halaqah_id, 'tasmi-aa'), mi = coalesce(mi, '{"tahun": 2026, "top": [["Interpersonal", 12], ["Kinestetik", 11], ["Logika", 9]]}'::jsonb) where id = 'q682bth';
update public.santri set kamar_id = coalesce(kamar_id, null), halaqah_id = coalesce(halaqah_id, 'tasmi-aa'), mi = coalesce(mi, '{"tahun": 2026, "top": [["Interpersonal", 11], ["Kinestetik", 10], ["Musikal", 10]]}'::jsonb) where id = '8zzk5jq';
update public.santri set kamar_id = coalesce(kamar_id, null), halaqah_id = coalesce(halaqah_id, 'tasmi-ri'), mi = coalesce(mi, '{"tahun": 2026, "top": [["Interpersonal", 11], ["Visual", 10], ["Kinestetik", 10]]}'::jsonb) where id = 'zh1p6vs';
update public.santri set kamar_id = coalesce(kamar_id, null), halaqah_id = coalesce(halaqah_id, 'tasmi-az'), mi = coalesce(mi, '{"tahun": 2026, "top": [["Musikal", 10], ["Linguistik", 9], ["Logika", 9]]}'::jsonb) where id = 'drol2wi';
update public.santri set kamar_id = coalesce(kamar_id, null), halaqah_id = coalesce(halaqah_id, 'tasmi-az'), mi = coalesce(mi, '{"tahun": 2026, "top": [["Musikal", 12], ["Interpersonal", 10], ["Intrapersonal", 10]]}'::jsonb) where id = 'fmbc535';
update public.santri set kamar_id = coalesce(kamar_id, null), halaqah_id = coalesce(halaqah_id, 'tasmi-ri'), mi = coalesce(mi, '{"tahun": 2026, "top": [["Linguistik", 9], ["Logika", 9], ["Kinestetik", 9]]}'::jsonb) where id = 'vz3mkyn';
update public.santri set kamar_id = coalesce(kamar_id, null), halaqah_id = coalesce(halaqah_id, 'tasmi-ri'), mi = coalesce(mi, '{"tahun": 2026, "top": [["Kinestetik", 11], ["Visual", 8], ["Intrapersonal", 8]]}'::jsonb) where id = 'rdx309i';
update public.santri set kamar_id = coalesce(kamar_id, null), halaqah_id = coalesce(halaqah_id, 'tasmi-az'), mi = coalesce(mi, '{"tahun": 2026, "top": [["Kinestetik", 11], ["Intrapersonal", 11], ["Interpersonal", 9]]}'::jsonb) where id = '6a92j23';
update public.santri set kamar_id = coalesce(kamar_id, null), halaqah_id = coalesce(halaqah_id, 'tasmi-az'), mi = coalesce(mi, '{"tahun": 2026, "top": [["Visual", 11], ["Intrapersonal", 11], ["Linguistik", 9]]}'::jsonb) where id = 'qhexhx2';
update public.santri set kamar_id = coalesce(kamar_id, null), halaqah_id = coalesce(halaqah_id, 'tasmi-ri'), mi = coalesce(mi, '{"tahun": 2026, "top": [["Logika", 12], ["Visual", 12], ["Kinestetik", 12]]}'::jsonb) where id = '5aq1izk';
update public.santri set kamar_id = coalesce(kamar_id, null), halaqah_id = coalesce(halaqah_id, 'tasmi-ri'), mi = coalesce(mi, '{"tahun": 2026, "top": [["Interpersonal", 12], ["Kinestetik", 11], ["Linguistik", 10]]}'::jsonb) where id = 'jcd6ie9';
update public.santri set kamar_id = coalesce(kamar_id, null), halaqah_id = coalesce(halaqah_id, 'tasmi-ri'), mi = coalesce(mi, '{"tahun": 2026, "top": [["Kinestetik", 12], ["Logika", 10], ["Musikal", 10]]}'::jsonb) where id = '5gdqd4v';
update public.santri set kamar_id = coalesce(kamar_id, null), halaqah_id = coalesce(halaqah_id, 'tasmi-bn'), mi = coalesce(mi, '{"tahun": 2026, "top": [["Musikal", 10], ["Kinestetik", 9], ["Interpersonal", 9]]}'::jsonb) where id = '64v2586';
update public.santri set kamar_id = coalesce(kamar_id, null), halaqah_id = coalesce(halaqah_id, 'tasmi-ri'), mi = coalesce(mi, '{"tahun": 2026, "top": [["Kinestetik", 11], ["Musikal", 11], ["Intrapersonal", 11]]}'::jsonb) where id = 't4ps38j';
update public.santri set kamar_id = coalesce(kamar_id, null), halaqah_id = coalesce(halaqah_id, 'tasmi-ri'), mi = coalesce(mi, '{"tahun": 2026, "top": [["Intrapersonal", 12], ["Linguistik", 8], ["Visual", 8]]}'::jsonb) where id = 'ko466rh';
update public.santri set kamar_id = coalesce(kamar_id, null), halaqah_id = coalesce(halaqah_id, 'tasmi-bn'), mi = coalesce(mi, '{"tahun": 2026, "top": [["Kinestetik", 11], ["Visual", 10], ["Interpersonal", 10]]}'::jsonb) where id = '7912fv3';
update public.santri set kamar_id = coalesce(kamar_id, null), halaqah_id = coalesce(halaqah_id, 'tasmi-bn'), mi = coalesce(mi, '{"tahun": 2026, "top": [["Visual", 10], ["Kinestetik", 9], ["Musikal", 9]]}'::jsonb) where id = 'gqq0l1e';
update public.santri set kamar_id = coalesce(kamar_id, null), halaqah_id = coalesce(halaqah_id, 'tasmi-bn'), mi = coalesce(mi, '{"tahun": 2026, "top": [["Kinestetik", 12], ["Interpersonal", 10], ["Intrapersonal", 10]]}'::jsonb) where id = 'xqphpgm';
update public.santri set kamar_id = coalesce(kamar_id, null), halaqah_id = coalesce(halaqah_id, 'tasmi-bn'), mi = coalesce(mi, '{"tahun": 2026, "top": [["Kinestetik", 9], ["Musikal", 9], ["Interpersonal", 9]]}'::jsonb) where id = 'gpc1z2q';
alter table public.santri enable trigger trg_log_santri;
select public.catat('Data kepesantrenan disiapkan (patch-06)', 'kamar, halaqah, hasil tes MI; NISN & NIK santri dikosongkan', null);

-- tambahan 12 Des 2026: Usth. Abel = Nur Ainabillah (NA); kamar santri putra
update public.kelompok set guru_kode = 'NA' where id = 'kamar1pi';
update public.guru set aktif = false where kode = 'AB';   -- hanya ada bila patch versi awal sempat dijalankan
update public.santri set kamar_id = 'ibnurusydi' where kelas_id in ('2Pa','3Pa') and kamar_id is null;
update public.santri set kamar_id = 'ibnubatutah' where kelas_id in ('IntPa','5Pa') and kamar_id is null;
