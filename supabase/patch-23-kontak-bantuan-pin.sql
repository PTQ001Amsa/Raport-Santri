-- patch-23: nomor WhatsApp untuk bantuan "Lupa PIN" (Ust. Raihan, kode guru RI) bisa dibaca dari halaman masuk.
-- Nomor TIDAK ditulis di kode aplikasi; diambil dari tabel kontak_guru (diisi/diubah admin di Data Guru).
-- Fungsi ini dapat dipanggil sebelum login, jadi nomor itu terlihat oleh siapa pun yang membuka dialog "Lupa PIN?".
-- Hanya satu nomor (kode RI) yang dikembalikan; tabel kontak_guru tetap tertutup untuk selain admin.
create or replace function public.kontak_bantuan_pin() returns text
language sql stable security definer set search_path = public as $$
  select no_wa from public.kontak_guru where kode = 'RI'
$$;
revoke all on function public.kontak_bantuan_pin() from public;
grant execute on function public.kontak_bantuan_pin() to anon, authenticated;
