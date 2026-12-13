-- =====================================================================
-- PATCH-10 (13 Des 2026) — Catatan Pelanggaran Santri di raport kepesantrenan
-- Catatan berasal dari Bag. Bahasa, Bag. Keamanan, Bag. Peribadatan; DIINPUT oleh wali kelas.
-- Isi (jsonb, per baris i): r{i}_waktu (YYYY-MM-DD), r{i}_bagian, r{i}_jenis (pelanggaran), r{i}_kat (Ringan/Sedang/Berat)
-- =====================================================================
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
