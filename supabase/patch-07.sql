-- =====================================================================
-- patch-07 (12 Des 2026): kamar & halaqah tasmi putri + hasil tes MI putri, nama kamar tanpa keterangan,
-- akun musyrif/muhaffidh per guru (satu akun bisa memegang beberapa kamar), 2 akun Bagian Pengajaran,
-- permintaan ganti PIN ("Lupa PIN?") yang diproses Bagian Pengajaran, Kesenian dihapus.
-- Aman diulang. Akun baru dibuat terpisah lewat akun.sql (PIN awal tidak disimpan di repo).
-- =====================================================================

-- 1) KAMAR & HALAQAH ------------------------------------------------------------
insert into public.kelompok (id, jenis, nama, pp, guru_kode, urutan) values
  ('ibnusina', 'kamar', 'Ibnu Sina', 'Pa', 'AF', 1),
  ('ibnurusydi', 'kamar', 'Ibnu Rusydi', 'Pa', 'IL', 2),
  ('ibnubatutah', 'kamar', 'Ibnu Batutah', 'Pa', 'AZ', 3),
  ('kamar1pi', 'kamar', 'Kamar 1', 'Pi', 'NA', 4),
  ('kamar2pi', 'kamar', 'Kamar 2', 'Pi', 'NA', 5),
  ('kamar3pi', 'kamar', 'Kamar 3', 'Pi', 'NA', 6),
  ('kamar4pi', 'kamar', 'Kamar 4', 'Pi', 'NA', 7),
  ('kamar5pi', 'kamar', 'Kamar 5', 'Pi', 'NA', 8),
  ('kamar6pi', 'kamar', 'Kamar 6', 'Pi', 'RV', 9),
  ('tasmi-bn', 'halaqah', 'Halaqah Ust. Hasbi', 'Pa', 'BN', 11),
  ('tasmi-ri', 'halaqah', 'Halaqah Ust. Raihan', 'Pa', 'RI', 12),
  ('tasmi-az', 'halaqah', 'Halaqah Ust. Azmi', 'Pa', 'AZ', 13),
  ('tasmi-aa', 'halaqah', 'Halaqah Ust. Alfarisi', 'Pa', 'AA', 14),
  ('tasmi-il', 'halaqah', 'Halaqah Ust. Ilham', 'Pa', 'IL', 15),
  ('tasmi-af', 'halaqah', 'Halaqah Ust. Arif', 'Pa', 'AF', 16),
  ('tasmi-im', 'halaqah', 'Halaqah Ust. Ihsan', 'Pa', 'IM', 17),
  ('tasmi-ns', 'halaqah', 'Halaqah Usth. Nana', 'Pi', 'NS', 21),
  ('tasmi-rv', 'halaqah', 'Halaqah Usth. Revina', 'Pi', 'RV', 22),
  ('tasmi-na', 'halaqah', 'Halaqah Usth. Nur Ainabillah', 'Pi', 'NA', 23),
  ('tasmi-ah', 'halaqah', 'Halaqah Usth. Hilda', 'Pi', 'AH', 24),
  ('tasmi-rh', 'halaqah', 'Halaqah Usth. Rini', 'Pi', 'RH', 25)
on conflict (id) do update set jenis = excluded.jenis, nama = excluded.nama, pp = excluded.pp, guru_kode = excluded.guru_kode, urutan = excluded.urutan;

-- santri putri: kamar, halaqah tasmi, hasil tes MI
update public.santri s set kamar_id = v.kamar, halaqah_id = v.halaqah, mi = v.mi::jsonb
from (values
  ('qspkrxb', 'kamar2pi', 'tasmi-rv', '{"tahun": 2026, "top": [["Interpersonal", 11], ["Linguistik", 10], ["Logika", 10]]}'),
  ('cco9bew', 'kamar4pi', 'tasmi-rv', '{"tahun": 2026, "top": [["Kinestetik", 9], ["Intrapersonal", 9], ["Visual", 8]]}'),
  ('sdo4fgs', 'kamar2pi', 'tasmi-na', '{"tahun": 2026, "top": [["Logika", 10], ["Visual", 8], ["Interpersonal", 8]]}'),
  ('d71exj3', 'kamar3pi', 'tasmi-ns', '{"tahun": 2026, "top": [["Visual", 11], ["Interpersonal", 10], ["Intrapersonal", 10]]}'),
  ('3lkqprk', 'kamar1pi', 'tasmi-ns', '{"tahun": 2026, "top": [["Kinestetik", 10], ["Interpersonal", 9], ["Intrapersonal", 9]]}'),
  ('alx0o5q', 'kamar1pi', 'tasmi-rh', '{"tahun": 2026, "top": [["Visual", 9], ["Musikal", 9], ["Linguistik", 8]]}'),
  ('6acsroo', 'kamar3pi', 'tasmi-rv', '{"tahun": 2026, "top": [["Kinestetik", 10], ["Linguistik", 9], ["Interpersonal", 9]]}'),
  ('in9ylnz', 'kamar2pi', 'tasmi-ah', '{"tahun": 2026, "top": [["Linguistik", 8], ["Visual", 8], ["Interpersonal", 8]]}'),
  ('b72hk3w', 'kamar4pi', 'tasmi-ah', '{"tahun": 2026, "top": [["Linguistik", 10], ["Logika", 10], ["Musikal", 10]]}'),
  ('j84qczy', 'kamar6pi', 'tasmi-rv', '{"tahun": 2026, "top": [["Visual", 12], ["Intrapersonal", 12], ["Linguistik", 10]]}'),
  ('3qzgko0', 'kamar3pi', 'tasmi-rh', '{"tahun": 2026, "top": [["Linguistik", 11], ["Visual", 11], ["Intrapersonal", 11]]}'),
  ('zroq5t0', 'kamar1pi', 'tasmi-rv', '{"tahun": 2026, "top": [["Linguistik", 11], ["Musikal", 11], ["Interpersonal", 10]]}'),
  ('zuzwibz', 'kamar5pi', 'tasmi-ns', '{"tahun": 2026, "top": [["Musikal", 12], ["Visual", 10], ["Intrapersonal", 10]]}'),
  ('1dmcc6t', 'kamar6pi', 'tasmi-na', '{"tahun": 2026, "top": [["Kinestetik", 9], ["Visual", 8], ["Intrapersonal", 8]]}'),
  ('gujp3vx', 'kamar6pi', 'tasmi-ah', '{"tahun": 2026, "top": [["Interpersonal", 12], ["Kinestetik", 11], ["Intrapersonal", 11]]}'),
  ('ggh01im', 'kamar2pi', 'tasmi-rh', '{"tahun": 2026, "top": [["Interpersonal", 12], ["Logika", 11], ["Kinestetik", 11]]}'),
  ('1ppwtuo', 'kamar6pi', 'tasmi-rv', '{"tahun": 2026, "top": [["Linguistik", 9], ["Kinestetik", 9], ["Interpersonal", 9]]}'),
  ('5rq83sf', 'kamar6pi', 'tasmi-ns', '{"tahun": 2026, "top": [["Musikal", 12], ["Logika", 11], ["Interpersonal", 11]]}'),
  ('7hss6po', 'kamar3pi', 'tasmi-ah', '{"tahun": 2026, "top": [["Intrapersonal", 12], ["Musikal", 11], ["Interpersonal", 11]]}'),
  ('yytomzf', 'kamar6pi', 'tasmi-rh', '{"tahun": 2026, "top": [["Visual", 11], ["Musikal", 11], ["Interpersonal", 10]]}'),
  ('vvji8bz', 'kamar5pi', 'tasmi-ah', '{"tahun": 2026, "top": [["Interpersonal", 12], ["Visual", 11], ["Intrapersonal", 10]]}'),
  ('gmcii82', 'kamar6pi', 'tasmi-ns', '{"tahun": 2026, "top": [["Linguistik", 12], ["Visual", 12], ["Kinestetik", 12]]}'),
  ('4mvp2p0', 'kamar1pi', 'tasmi-na', '{"tahun": 2026, "top": [["Intrapersonal", 12], ["Musikal", 10], ["Interpersonal", 10]]}'),
  ('0qqtk4s', 'kamar6pi', 'tasmi-rh', '{"tahun": 2026, "top": [["Linguistik", 10], ["Kinestetik", 9], ["Musikal", 9]]}'),
  ('hrdy2z0', 'kamar6pi', 'tasmi-na', '{"tahun": 2026, "top": [["Kinestetik", 9], ["Interpersonal", 9], ["Logika", 8]]}')
) v(id, kamar, halaqah, mi) where s.id = v.id;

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

-- akun musyrif lama (per kamar) -> per guru; email ikut diganti
do $$ declare r record; begin
  for r in select * from (values ('musyrif.ibnusina@ptqamsa.id','musyrif.af@ptqamsa.id','AF'),
                                 ('musyrif.ibnurusydi@ptqamsa.id','musyrif.il@ptqamsa.id','IL'),
                                 ('musyrif.ibnubatutah@ptqamsa.id','musyrif.az@ptqamsa.id','AZ'),
                                 ('musyrif.kamar1pi@ptqamsa.id','musyrif.na@ptqamsa.id','NA'),
                                 ('musyrif.kamar2pi@ptqamsa.id','musyrif.rv@ptqamsa.id','RV')) v(lama, baru, guru) loop
    update auth.users set email = r.baru, raw_app_meta_data = (raw_app_meta_data - 'kelompok') || jsonb_build_object('guru', r.guru), updated_at = now()
     where email = r.lama;
    update auth.identities set identity_data = identity_data || jsonb_build_object('email', r.baru)
     where provider = 'email' and identity_data ->> 'email' = r.lama;
  end loop;
  -- Kamar 3 putri kini dipegang Usth. Nur Ainabillah: akun lama dinonaktifkan
  update auth.users set email = 'nonaktif.kamar3pi@ptqamsa.id', raw_app_meta_data = raw_app_meta_data - 'role' - 'kelompok',
         banned_until = 'infinity', updated_at = now() where email = 'musyrif.kamar3pi@ptqamsa.id';
  update auth.identities set identity_data = identity_data || '{"email":"nonaktif.kamar3pi@ptqamsa.id"}'::jsonb
   where provider = 'email' and identity_data ->> 'email' = 'musyrif.kamar3pi@ptqamsa.id';
  -- muhaffidh: tahfizh.<kode>@ -> guru = <KODE>
  update auth.users set raw_app_meta_data = (raw_app_meta_data - 'kelompok') || jsonb_build_object('guru', upper(split_part(split_part(email, '@', 1), '.', 2)))
   where email like 'tahfizh.%@ptqamsa.id';
  -- Bagian Pengajaran: akun lama = Ust. Raihan (RI); akun kedua (Usth. Yuni) dibuat lewat akun.sql
  update auth.users set raw_app_meta_data = raw_app_meta_data || '{"guru":"RI"}'::jsonb where email = 'pengajaran@ptqamsa.id';
end $$;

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
