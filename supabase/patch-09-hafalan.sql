alter table public.santri add column if not exists hafalan jsonb;
comment on column public.santri.hafalan is 'Capaian hafalan terakhir dari Bagian Ketahfidhan: juz, kaca | surah+ayat, total (kaca). Bawaan untuk raport kepesantrenan; muhaffidh boleh mengubah di nilai_pesantren.';
-- (Sudah dijalankan di database 13 Des 2026.) Isian hafalan per santri dari Bagian Ketahfidhan TIDAK disimpan di repo publik;
-- datanya ada di tools/seed-santri.sql (kolom hafalan) di komputer pengelola.