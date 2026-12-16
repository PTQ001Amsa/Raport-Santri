-- =====================================================================
-- PATCH 17 (16 Des 2026) — gabung akun Direktur Pesantren ke Majelis Kyai.
-- Akun pimpinan@ptqamsa.id menjadi akun bersama "Majelis Kyai" untuk
-- Pengasuh, Kepala Mu'adalah, dan Direktur Pesantren (hanya melihat/mencetak).
-- Akun direktur@ptqamsa.id dinonaktifkan dan sesinya dicabut.
-- Aman diulang.
-- =====================================================================

-- Nonaktifkan akun direktur lama; jangan sampai muncul sebagai akun terblokir biasa.
update auth.users
   set banned_until = 'infinity',
       raw_app_meta_data = (coalesce(raw_app_meta_data, '{}'::jsonb) - 'wajib_ganti_pin' - 'diblokir')
                            || '{"nonaktif":"digabung ke Majelis Kyai"}'::jsonb,
       updated_at = now()
 where email = 'direktur@ptqamsa.id';

-- Cabut sesi yang masih aktif pada akun direktur lama.
delete from auth.sessions s
 using auth.users u
 where s.user_id = u.id
   and u.email = 'direktur@ptqamsa.id';
