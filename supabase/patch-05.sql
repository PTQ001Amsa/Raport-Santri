-- Patch 05 (12 Des 2026): NIS santri & NIK (nomor induk karyawan) guru
-- Sumber: NIS Santri dan NIK Guru.xlsx. NIS 14 digit tanpa titik ditulis ulang dengan format bertitik.
-- Baris NIS santri dihapus dari repo publik (sudah dijalankan di database).


update public.guru set nik = '2122.15.11.20.1.001' where kode = 'AM';
update public.guru set nik = '2122.15.11.20.1.003' where kode = 'ZB';
update public.guru set nik = '2122.15.11.20.1.006' where kode = 'SM';
update public.guru set nik = '2122.30.05.21.1.013' where kode = 'NH';
update public.guru set nik = '2122.30.05.21.1.014' where kode = 'RI';
update public.guru set nik = '2627.31.03.26.1.001' where kode = 'AA';
update public.guru set nik = '2627.31.03.26.1.002' where kode = 'AF';
update public.guru set nik = '2627.21.06.26.1.006' where kode = 'IM';
update public.guru set nik = '2627.21.06.26.1.005' where kode = 'IL';
update public.guru set nik = '2526.04.04.25.1.001' where kode = 'AZ';
update public.guru set nik = '2223.14.03.23.1.002' where kode = 'IB';
update public.guru set nik = '2223.14.03.23.1.003' where kode = 'YP';
update public.guru set nik = '2425.24.04.24.1.002' where kode = 'NA';
update public.guru set nik = '2526.18.06.25.1.009' where kode = 'NS';
update public.guru set nik = '2627.26.06.26.1.004' where kode = 'RH';
update public.guru set nik = '2627.26.06.26.1.003' where kode = 'AH';
update public.guru set nik = '2627.06.06.26.1.006' where kode = 'RV';
