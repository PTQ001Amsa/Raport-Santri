-- patch-24: nilai (Ulum / Maharah) tidak boleh di bawah 10. Kosong (null) = belum diisi dan tetap boleh.
-- Jalankan setelah semua nilai 0 sampai 9 sudah dinaikkan menjadi 10 (bila masih ada, perintah ini akan gagal).
alter table public.nilai drop constraint if exists nilai_minimal_10;
alter table public.nilai add constraint nilai_minimal_10
  check ((ulum is null or ulum >= 10) and (maharah is null or maharah >= 10));
