-- =====================================================================
-- PATCH 15 (15 Des 2026) — mapel baru. Aman diulang.
--   Fiqih Praktek Ibadah (Ilmu Keislaman, setelah Fiqih)
--   Ujian Lisan Bahasa Arab (Ilmu Kebahasaan > Bahasa Arab, paling akhir)
--   Ujian Lisan Bahasa Inggris (Ilmu Kebahasaan > Bahasa Inggris, paling akhir)
-- Dipasang di semua kelas; pengajar dipilih Admin di Data Mapel.
-- =====================================================================
insert into public.mapel (id, kelompok, nama_ar, nama_id, urutan) values
  ('fiqih_praktik', 'islam',   'التطبيق العملي للعبادات',        'Fiqih Praktek Ibadah',      7),
  ('lisan_arab',    'arab',    'الامتحان الشفهي للغة العربية',    'Ujian Lisan Bahasa Arab',   25),
  ('lisan_inggris', 'inggris', 'الامتحان الشفهي للغة الإنجليزية', 'Ujian Lisan Bahasa Inggris', 29)
on conflict (id) do update set kelompok = excluded.kelompok, nama_ar = excluded.nama_ar, nama_id = excluded.nama_id;

update public.mapel m set urutan = v.u from (values
  ('quran',1),('tafsir',2),('tajwid',3),('hadits',4),('mushthalah',5),('fiqih',6),('fiqih_praktik',7),('ushul_fiqih',8),
  ('tarikh',9),('tauhid',10),('dinul_islam',11),('adyan',12),('faraid',13),('b_arab',14),('khat',15),('insya',16),('imla',17),
  ('muhadatsah',18),('tarjamah',19),('mutholaah',20),('mahfuzhat',21),('nahwu',22),('shorof',23),('balaghah',24),('lisan_arab',25),
  ('b_inggris',26),('conversation',27),('grammar',28),('lisan_inggris',29),('b_indo',30),('mtk',31),('ipa',32),('tik',33),
  ('pkn',34),('ips',35),('akuntansi',36),('tarbiyah',37)) v(id, u) where m.id = v.id;

insert into public.kelas_mapel (kelas_id, mapel_id, guru_kode, pakai_maharah)
select k.id, x.mid, null, false from public.kelas k
cross join (values ('fiqih_praktik'), ('lisan_arab'), ('lisan_inggris')) x(mid)
on conflict do nothing;

-- 15b (15 Des 2026): jenis nilai "Maharah saja" untuk ujian praktik
alter table public.kelas_mapel add column if not exists hanya_maharah boolean not null default false;
update public.kelas_mapel set hanya_maharah = true, pakai_maharah = true where mapel_id in ('fiqih_praktik','lisan_arab','lisan_inggris');
