-- patch-22: nilai Ujian Al-Qur'an HANYA diisi muhaffidh (nilai_pesantren: bagian baca_quran, isi.uq).
-- Sebelumnya mapel "quran" di tabel nilai bisa diisi wali kelas (dan admin) sehingga ada dua sumber yang tidak nyambung:
-- isian muhaffidh tidak muncul di leger/raport. Mulai sekarang leger & raport membaca dari isi.uq,
-- dan tabel nilai menolak tulis/ubah/hapus baris mapel_id = 'quran' dari siapa pun lewat API.
-- Baris lama (isian wali kelas) tetap tersimpan, hanya tidak dipakai lagi. Aman dijalankan berulang.

drop policy if exists nilai_tulis on public.nilai;
create policy nilai_tulis on public.nilai for all to authenticated
  using (mapel_id <> 'quran' and boleh_tulis_kelas(kelas_santri(santri_id)) and not terkunci(semester, kelas_santri(santri_id)))
  with check (mapel_id <> 'quran' and boleh_tulis_kelas(kelas_santri(santri_id)) and not terkunci(semester, kelas_santri(santri_id)));
