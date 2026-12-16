# Raport-Santri

Sistem **Raport Digital** Mu'adalah Mu'allimien — Pesantren Tadabbur Al-Qur'an Amsa001.

Wali kelas menginput nilai dari para pengajar, sistem menghitung rata-rata, nilai akhir, dan peringkat, lalu raport dicetak dalam **versi Arab dan versi Indonesia** (kertas F4).

## Arsitektur

- `Raport Digital.html`: seluruh aplikasi (HTML, CSS, JavaScript biasa). Tanpa framework dan tanpa proses build.
- Data disimpan di **Supabase** (PostgreSQL + Auth). Akses dijaga oleh *Row Level Security*, sehingga wali kelas hanya bisa membaca dan mengubah kelasnya sendiri.
- Aplikasi di-host lewat **GitHub Pages** dan bisa dipasang di HP sebagai aplikasi (PWA, `manifest.webmanifest` + `sw.js`).
- **Mode coba** (nilai contoh, data hanya di perangkat) hanya muncul saat aplikasi dibuka dari komputer pengembang (`file://` atau `localhost`); di situs publik sudah ditutup sejak peluncuran 13 Des 2026.

## Peran akun

| Akun | Email | Hak |
|---|---|---|
| Bag. Pengajaran (2 akun) | `pengajaran@ptqamsa.id` (Ust. Raihan), `pengajaran.yuni@ptqamsa.id` (Usth. Yuni) | Semua kelas; data santri, guru, mapel, bank kalimat, pengaturan; memproses permintaan atur ulang PIN |
| Wali Kelas (8 akun) | `wali.1pa@`, `wali.2pa@`, `wali.3pa@`, `wali.intpa@`, `wali.5pa@`, `wali.1pi@`, `wali.2pi@`, `wali.3pi@` (domain `ptqamsa.id`) | Input nilai, absensi, akhlak, nasihat, dan menerbitkan raport kelasnya |
| Majelis Kyai (Pengasuh, Kepala Mu'adalah, Direktur Pesantren) | `pimpinan@ptqamsa.id` | Hanya melihat dan mencetak; satu akun untuk ketiga kyai |
| Admin (paling bawah di daftar akun) | `admin@ptqamsa.id` (`app_metadata.super = true`) | Akses penuh, ditambah **Lihat sebagai…**: membuka aplikasi persis seperti akun mana pun tanpa memakai akun/PIN akun itu. Perubahan tercatat atas nama Admin |
| Bagian Bahasa | `bahasa@ptqamsa.id` | Raport kepesantrenan: Muhadloroh (semua kelas) |
| Bagian Ekstrakurikuler | `ekskul@ptqamsa.id` | Raport kepesantrenan: Pramuka, Olahraga (semua kelas) |
| Musyrif kamar / Wali Asuh (1 akun per guru) | `musyrif.<kode guru>@` — af (Ibnu Sina), il (Ibnu Rusydi), az (Ibnu Batutah), na (Kamar 1–5 putri), rv (Kamar 6 putri) | Kebersihan, Kejujuran, Disiplin, Ibadah, Pembiasaan Baik untuk santri di semua kamar yang dipegangnya; tanda tangan Wali Asuh |
| Muhaffidh/ah (1 akun per guru, 12 akun) | `tahfizh.<kode guru>@` — bn, ri, az, aa, il, af, im (putra); ns, rv, na, ah, rh (putri) | Bacaan & Hafalan Al-Qur'an untuk anggota halaqahnya |

Wali kelas juga mengisi **Project Work atau Kegiatan Praktik** (dipilih per santri; raport hanya mencetak yang dipilih) di raport kepesantrenan, serta Keorganisasian untuk Kelas 5 dan Kelas Intensif.

PIN adalah password akun di Supabase Auth: **tepat 6 angka**. PIN awal disampaikan kepada guru lewat pesan pribadi dan **tidak ditulis di repo ini**; server hanya menyimpan hash-nya di tabel `rahasia` yang tidak bisa dibaca akun mana pun (`patch-12-sesi-pin.sql`). Setiap akun **wajib membuat PIN baru** saat pertama masuk. PIN baru tidak boleh PIN awal, angka kembar (111111), atau angka berurutan (234567), tidak boleh sama dengan PIN saat ini, dan **tidak boleh sama dengan PIN guru lain** (ditolak oleh server). Akun-akun milik guru yang sama (mis. wali kelas sekaligus muhaffidh) **boleh** memakai PIN yang sama; pemilik akun dibaca dari `app_metadata.guru` atau wali kelas kelasnya (`patch-08.sql`). Akun bersama (Bag. Bahasa, Bag. Ekskul) dan Pimpinan tetap harus unik. Bagian Pengajaran bisa mengembalikan PIN akun lain ke PIN awal (tab Pengaturan), tanpa pernah mengetahui PIN barunya. Selama akun masih memakai PIN awal/sementara, server tidak memberinya peran apa pun (tidak bisa membaca atau mengubah data) dan aplikasi hanya menampilkan halaman *Buat PIN baru* (`patch-11-keamanan.sql`). NIK santri tidak disimpan di repo ini. Sesi yang dicabut di server (`delete from auth.sessions`) langsung kehilangan akses dan perangkatnya otomatis keluar. Setelah raport terbit, Admin/Bag. Pengajaran mendapat pengingat untuk mengunduh seluruh raport (PDF) dan cadangan data (Pengaturan → Unduh raport & cadangan data).

## Cara memasang

1. Buat project baru di [supabase.com](https://supabase.com).
2. Buka **SQL Editor**, lalu jalankan berurutan:
   1. `supabase/schema.sql`: tabel, aturan akses, dan fungsi.
   2. `supabase/seed.sql`: data awal (kelas, guru, mapel per kelas, santri beserta NIK, bank kalimat).
   3. `supabase/patch-01.sql`: **hanya** bila `seed.sql` versi lama (sebelum 11 Des 2026) sudah terlanjur dijalankan. Isinya NIK santri, ejaan nama guru, nama Arab Kepala Mu'adalah, dan 5 template nasihat. Aman diulang.
3. Bila database dibuat dengan `schema.sql` versi sebelum 11 Des 2026, jalankan `supabase/patch-02.sql` (fungsi PIN) dan `supabase/patch-03.sql` (hak akses tabel), dan `supabase/patch-04.sql` (log aktivitas). Lalu jalankan `supabase/patch-05.sql` (NIS & NIK guru), `supabase/patch-06.sql` (raport kepesantrenan), dan `supabase/akun.sql` (membuat 25 akun; ganti `PIN_AWAL` dengan PIN awal 6 angka sebelum menjalankan).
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

## Raport kepesantrenan (non-akademik)

Dokumen terpisah dari raport akademik, berbahasa Indonesia, **dua halaman F4**, predikat **A–D**. Isinya: Muhadloroh, Pramuka, Olahraga, Kebersihan & Kerapihan, Kejujuran, Disiplin dan Tanggung Jawab, Keorganisasian (Kelas 5 dan Kelas Intensif), Ibadah, Aktif Ikut dan/atau Memimpin Pembiasaan Baik, hasil tes Multiple Intelligence (tes awal tahun ajaran, diimpor dari `Hasil Tes MI 2026.xlsx`), **Project Work atau Kegiatan Praktik** (satu per santri; isian bisa disamakan untuk satu kelas), Perkembangan Bacaan dan Hafalan Al-Qur'an (Tajwid, Kefasihan, Kelancaran bacaan dan adab; capaian hafalan terisi dari data Bagian Ketahfidhan di kolom `santri.hafalan` dengan keterangan otomatis Lulus / Tidak Lulus Target Hafalan; plus jumlah **Khatam bin Nazhar** selama semester, diisi muhaffidh), dan **Catatan Pelanggaran** (dari Bag. Bahasa, Keamanan, Peribadatan; diinput wali kelas, maks. 5 catatan; tabel tetap dicetak kosong bila santri tidak punya catatan). Judul tiap bagian mencantumkan kode guru penilainya (Bag. Bahasa/Ekskul sesuai putra–putri, Wali Asuh, Wali Kelas untuk Keorganisasian); identitas memuat NIS dan NISN. Ditandatangani Wali Asuh, Wali Kelas, Kepala Mu'adalah, dan Pengasuh.

**Nilai akhlak raport akademik diambil dari kepesantrenan** (bukan diketik wali kelas): Ibadah ← Ibadah; Suluk ← Kejujuran + Disiplin dan Tanggung Jawab; Sosial ← Pembiasaan Baik; Kebersihan ← Kebersihan & Kerapihan. Konversi A = 95, B = 85, C = 75, D = 65, lalu dirata-rata. Nasihat wali kelas terisi otomatis dari template Bank Kalimat sesuai rata-rata Nilai Akhir akademik dan 4 nilai akhlak (bisa diubah per santri).

**Notifikasi (ikon lonceng):** dihitung dari data, berangka merah selama masih ada nilai yang belum diinput (milik sendiri maupun pengisi lain yang terkait). Hilang sendiri setelah lengkap. Raport tidak bisa diterbitkan **maupun dicetak** selama nilai belum lengkap.

- Kamar dan halaqah tiap santri diatur di tab **Data Santri**; guru pemegang kamar/halaqah diatur di **Data Guru**. Akun musyrif dan muhaffidh terikat ke kode guru, jadi bila satu guru memegang beberapa kamar, semuanya terbuka di akunnya.
- **Lupa PIN:** pemilik akun menekan *Lupa PIN?* di halaman masuk. Permintaan muncul di **Pengaturan** akun Bag. Pengajaran, yang memberi PIN sementara (atau mengembalikan ke PIN awal). PIN akun lain tidak bisa diatur ulang tanpa permintaan. Server: `patch-07.sql`.
- Di tab **Raport**, pilih *Jenis*: Akademik, Kepesantrenan, atau Keduanya (dicetak berurutan per santri).
- Penerbitan dan kunci terpisah dari raport akademik (`terbit_pesantren`).
- Database: jalankan `supabase/patch-06.sql`, lalu `supabase/akun.sql` untuk membuat 15 akun baru.

## Penerbitan raport

Wali kelas menekan **Terbitkan** setelah semua nilai wajib lengkap. Setelah terbit:

- Nilai kelas tersebut terkunci (dijaga di sisi server).
- Isi raport disimpan sebagai arsip (`terbit.snapshot`).
- Waktu terbit tercetak di footer setiap halaman.

Untuk koreksi, buka kunci lalu terbitkan ulang. Waktu dan versinya akan diperbarui, dan riwayatnya tersimpan di `terbit_log`.

## Pembaruan aplikasi

Setiap kali `Raport Digital.html` diubah, naikkan `VERSI` di `sw.js` supaya perangkat pengguna mengambil versi terbaru.
