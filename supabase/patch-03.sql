-- =====================================================================
-- PATCH 03 (11 Des 2026) — hak akses tabel untuk akun yang sudah masuk.
-- Project Supabase baru tidak lagi memberi hak tabel otomatis; tanpa ini semua akun mendapat
-- "permission denied". Siapa boleh membaca/mengubah baris mana tetap diatur oleh RLS.
-- Aman diulang.
-- =====================================================================
grant usage on schema public to authenticated;
grant select, insert, update, delete on public.pengaturan, public.guru, public.kelas, public.mapel, public.kelas_mapel,
  public.santri, public.bank_kalimat, public.nilai, public.rapor, public.terbit to authenticated;
grant select on public.terbit_log to authenticated;
grant usage, select on all sequences in schema public to authenticated;
-- tidak dipakai aplikasi; TRUNCATE juga melewati RLS
revoke truncate, trigger, references on all tables in schema public from authenticated, anon;
