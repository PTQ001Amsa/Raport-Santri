# Raport-Santri

Sistem **Raport Digital** Mu'adalah Mu'allimien — Pesantren Tadabbur Al-Qur'an Amsa001.

Wali kelas menginput nilai dari para pengajar, sistem menghitung rata-rata, nilai akhir, dan peringkat, lalu raport dicetak dalam **versi Arab dan versi Indonesia** (kertas F4).

## Arsitektur

- `Raport Digital.html`: seluruh aplikasi (HTML, CSS, JavaScript biasa). Tanpa framework dan tanpa proses build.
- Data disimpan di **Supabase** (PostgreSQL + Auth). Akses dijaga oleh *Row Level Security*, sehingga wali kelas hanya bisa membaca dan mengubah kelasnya sendiri.
- Aplikasi di-host lewat **GitHub Pages** dan bisa dipasang di HP sebagai aplikasi (PWA, `manifest.webmanifest` + `sw.js`).
- **Mode coba**: tanpa server pun aplikasi bisa dicoba dengan nilai contoh. Datanya hanya tersimpan di perangkat itu.

## Peran akun

| Akun | Email | Hak |
|---|---|---|
| Bagian Pengajaran | `pengajaran@ptqamsa.id` | Semua kelas; data santri, guru, mapel, bank kalimat, pengaturan, PIN akun lain |
| Wali Kelas (8 akun) | `wali.1pa@`, `wali.2pa@`, `wali.3pa@`, `wali.intpa@`, `wali.5pa@`, `wali.1pi@`, `wali.2pi@`, `wali.3pi@` (domain `ptqamsa.id`) | Input nilai, absensi, akhlak, nasihat, dan menerbitkan raport kelasnya |
| Pengasuh / Kepala Mu'adalah | `pimpinan@ptqamsa.id` | Hanya melihat dan mencetak |

PIN adalah password akun di Supabase Auth: **tepat 6 angka**. PIN awal semua akun adalah `PIN-AWAL`, dan setiap akun **wajib membuat PIN baru** saat pertama masuk. PIN baru tidak boleh `PIN-AWAL`, tidak boleh sama dengan PIN saat ini, dan **tidak boleh sama dengan PIN akun lain** (ditolak oleh server). Bagian Pengajaran bisa mengembalikan PIN akun lain ke PIN awal (tab Pengaturan), tanpa pernah mengetahui PIN barunya.

## Cara memasang

1. Buat project baru di [supabase.com](https://supabase.com).
2. Buka **SQL Editor**, lalu jalankan berurutan:
   1. `supabase/schema.sql`: tabel, aturan akses, dan fungsi.
   2. `supabase/seed.sql`: data awal (kelas, guru, mapel per kelas, santri beserta NIK, bank kalimat).
   3. `supabase/patch-01.sql`: **hanya** bila `seed.sql` versi lama (sebelum 11 Des 2026) sudah terlanjur dijalankan. Isinya NIK santri, ejaan nama guru, nama Arab Kepala Mu'adalah, dan 5 template nasihat. Aman diulang.
3. Bila database dibuat dengan `schema.sql` versi sebelum 11 Des 2026, jalankan `supabase/patch-02.sql` (fungsi PIN) dan `supabase/patch-03.sql` (hak akses tabel), dan `supabase/patch-04.sql` (log aktivitas). Lalu jalankan `supabase/akun.sql` (membuat 10 akun; ganti `PIN_AWAL` dengan PIN awal 6 angka sebelum menjalankan).
4. Buka **Project Settings → API**, salin *Project URL* dan *Publishable key* ke `Raport Digital.html`, di bagian:
   ```js
   const SB_URL = "https://<project-ref>.supabase.co";
   const SB_KEY = "sb_publishable_...";   // publishable key, BUKAN secret key
   ```
5. Aktifkan GitHub Pages: **Settings → Pages → Deploy from branch → `main` / root**.

NIK santri ikut disimpan di repositori ini atas keputusan pesantren (11 Des 2026). NIK hanya untuk arsip internal dan tidak dicetak di raport.

## Tampilan

- Tema **Editorial** dengan **mode siang** dan **mode malam**. Pilihannya ada di menu Lainnya/Akun (HP), di header (komputer), dan di tab Pengaturan. Pilihan disimpan per perangkat.
- Ikon hijau (`icon-*.png`, `favicon.png`) untuk wali kelas. Ikon biru (`icon-admin-*.png`, `favicon-admin.png`) untuk Bagian Pengajaran dan Pengasuh/Kepala Mu'adalah.

## Nasihat wali kelas

Ada 5 template nasihat sesuai kategori Rata-rata Akhir santri: Sangat Baik (≥ 90), Baik (80–89), Lumayan (70–79), Buruk (60–69), Sangat Buruk (< 60). Tombol isi massal memilih template otomatis untuk tiap santri, dan dialog per santri menyarankan template yang cocok.

## Aturan penilaian

- Nilai per mapel: **Ulum** (pengetahuan) wajib diisi, **Maharah** (keterampilan) opsional per mapel per kelas.
- **Nilai Akhir** mapel = (Ulum + Maharah) ÷ 2. Kalau mapel tidak memakai Maharah, Nilai Akhir = Ulum.
- **Rata-rata Akhir** = 20% Nilai Ujian Al-Qur'an + 80% Rata-rata Mapel. Bobotnya bisa diubah di Pengaturan.
- **Peringkat** dihitung per kelas. Nilai yang sama mendapat peringkat yang sama.
- KKM = 75.
- Predikat akhlak: A ≥ 90, B 80–89, C 70–79, D < 70.

## Penerbitan raport

Wali kelas menekan **Terbitkan** setelah semua nilai wajib lengkap. Setelah terbit:

- Nilai kelas tersebut terkunci (dijaga di sisi server).
- Isi raport disimpan sebagai arsip (`terbit.snapshot`).
- Waktu terbit tercetak di footer setiap halaman.

Untuk koreksi, buka kunci lalu terbitkan ulang. Waktu dan versinya akan diperbarui, dan riwayatnya tersimpan di `terbit_log`.

## Pembaruan aplikasi

Setiap kali `Raport Digital.html` diubah, naikkan `VERSI` di `sw.js` supaya perangkat pengguna mengambil versi terbaru.
