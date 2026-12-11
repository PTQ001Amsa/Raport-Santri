-- =====================================================================
-- PATCH 01 (11 Des 2026) — jalankan di SQL Editor bila seed.sql versi lama SUDAH dijalankan.
-- Isi: NIK santri, ejaan nama guru, nama Arab Kepala Mu'adalah, 5 template nasihat per kategori nilai.
-- Aman diulang. Dibuat otomatis oleh tools/seed.py
-- =====================================================================
alter table public.bank_kalimat drop constraint if exists bank_kalimat_predikat_check;
alter table public.bank_kalimat add constraint bank_kalimat_predikat_check check (predikat in ('A','B','C','D','E'));
update public.guru set nama = 'KH. Drs. Zubaidi, MM', nama_ar = 'كياهي الحاج دكتوراندوس زبيدي الماجستير' where kode = 'ZB';
update public.guru set nama = 'Azmi Najat Daraini', nama_ar = 'عَزْمِي نَجَات دَارَيْنِي' where kode = 'AZ';
update public.santri set nik = '3201261803140001' where id = 'sgemcuw' and nik is null;
update public.santri set nik = '3174080511131001' where id = 'mecz7nw' and nik is null;
update public.santri set nik = '3203050505140007' where id = 'bcwpx24' and nik is null;
update public.santri set nik = '3201260701140001' where id = 'ek5s40q' and nik is null;
update public.santri set nik = '3201262408120001' where id = '5yae964' and nik is null;
update public.santri set nik = '3201252612120003' where id = 'wce75us' and nik is null;
update public.santri set nik = '3201243001140002' where id = '26eyz3u' and nik is null;
update public.santri set nik = '3201262904140002' where id = 'f9sukc2' and nik is null;
update public.santri set nik = '3201121106140001' where id = 'f6pxrh3' and nik is null;
update public.santri set nik = '3201262610130001' where id = '3pk4g6q' and nik is null;
update public.santri set nik = '3201251608140001' where id = 'i540mji' and nik is null;
update public.santri set nik = '3175012010131004' where id = 'e4f2bdy' and nik is null;
update public.santri set nik = '3201242712130001' where id = 'im355tf' and nik is null;
update public.santri set nik = '3201262101140001' where id = 'r7c7mmr' and nik is null;
update public.santri set nik = '3201242602140006' where id = 'ismgxwc' and nik is null;
update public.santri set nik = '3513192606130002' where id = 'ooew04h' and nik is null;
update public.santri set nik = '3201262212130003' where id = '2cdosbh' and nik is null;
update public.santri set nik = '3202082105130002' where id = 'scjw29m' and nik is null;
update public.santri set nik = '3276060207130001' where id = 'dc1mcbl' and nik is null;
update public.santri set nik = '3202411012120001' where id = 'xcwjebj' and nik is null;
update public.santri set nik = '3201241502131001' where id = 'ple489n' and nik is null;
update public.santri set nik = '3201262011120001' where id = 'ug7yoi1' and nik is null;
update public.santri set nik = '3201261409120004' where id = 'n26n2bv' and nik is null;
update public.santri set nik = '3201251307120001' where id = 'bvzhu4g' and nik is null;
update public.santri set nik = '3174030112121003' where id = 'bpp9cao' and nik is null;
update public.santri set nik = '1608022611120001' where id = 'd4zc1hk' and nik is null;
update public.santri set nik = '3276101910120002' where id = 'hxqozjs' and nik is null;
update public.santri set nik = '3174090902121007' where id = '1rjz4wl' and nik is null;
update public.santri set nik = '3202100208120001' where id = 'mla05n5' and nik is null;
update public.santri set nik = '3271012605120001' where id = 'cmjket0' and nik is null;
update public.santri set nik = '3276101910120002' where id = 'q682bth' and nik is null;
update public.santri set nik = '3201261106130002' where id = '8zzk5jq' and nik is null;
update public.santri set nik = '3174082502121001' where id = 'zh1p6vs' and nik is null;
update public.santri set nik = '3203030108110006' where id = 'drol2wi' and nik is null;
update public.santri set nik = '1305050909110001' where id = 'fmbc535' and nik is null;
update public.santri set nik = '3174050508111004' where id = 'vz3mkyn' and nik is null;
update public.santri set nik = '3201351702120001' where id = 'rdx309i' and nik is null;
update public.santri set nik = '3174080804121001' where id = '6a92j23' and nik is null;
update public.santri set nik = '3201260608110004' where id = 'qhexhx2' and nik is null;
update public.santri set nik = '3202350606110001' where id = '5aq1izk' and nik is null;
update public.santri set nik = '3674022803090008' where id = 'jcd6ie9' and nik is null;
update public.santri set nik = '5204270506100001' where id = '5gdqd4v' and nik is null;
update public.santri set nik = '3174032011110002' where id = '64v2586' and nik is null;
update public.santri set nik = '3201252402100003' where id = 't4ps38j' and nik is null;
update public.santri set nik = '3276072904100002' where id = 'ko466rh' and nik is null;
update public.santri set nik = '3201252809090008' where id = '7912fv3' and nik is null;
update public.santri set nik = '3201101401090006' where id = 'gqq0l1e' and nik is null;
update public.santri set nik = '3174050212090005' where id = 'xqphpgm' and nik is null;
update public.santri set nik = '3174042812091004' where id = 'gpc1z2q' and nik is null;
update public.santri set nik = '3272014910130000' where id = 'qspkrxb' and nik is null;
update public.santri set nik = '3201244410140001' where id = 'cco9bew' and nik is null;
update public.santri set nik = '3174035005131003' where id = 'sdo4fgs' and nik is null;
update public.santri set nik = '3276055802140004' where id = 'd71exj3' and nik is null;
update public.santri set nik = '3201266412130001' where id = '3lkqprk' and nik is null;
update public.santri set nik = '3174035508131001' where id = 'alx0o5q' and nik is null;
update public.santri set nik = '3173045801141005' where id = '6acsroo' and nik is null;
update public.santri set nik = '3201275207131002' where id = 'in9ylnz' and nik is null;
update public.santri set nik = '3201266409120002' where id = 'b72hk3w' and nik is null;
update public.santri set nik = '3201266604120003' where id = 'j84qczy' and nik is null;
update public.santri set nik = '3201266907120001' where id = '3qzgko0' and nik is null;
update public.santri set nik = '3275025406130002' where id = 'zroq5t0' and nik is null;
update public.santri set nik = '3201266210120002' where id = 'zuzwibz' and nik is null;
update public.santri set nik = '3305094704120004' where id = '1dmcc6t' and nik is null;
update public.santri set nik = '3203077009120002' where id = 'gujp3vx' and nik is null;
update public.santri set nik = '3273226111120004' where id = 'ggh01im' and nik is null;
update public.santri set nik = '3216084104120011' where id = '1ppwtuo' and nik is null;
update public.santri set nik = '3216085806120008' where id = '5rq83sf' and nik is null;
update public.santri set nik = '3216084904120008' where id = '7hss6po' and nik is null;
update public.santri set nik = '3202355305110001' where id = 'yytomzf' and nik is null;
update public.santri set nik = '3202355209110001' where id = 'vvji8bz' and nik is null;
update public.santri set nik = '3174086807121005' where id = 'gmcii82' and nik is null;
update public.santri set nik = '3175066506111010' where id = '4mvp2p0' and nik is null;
update public.santri set nik = '3202355905120003' where id = '0qqtk4s' and nik is null;
update public.santri set nik = '3201245011110001' where id = 'hrdy2z0' and nik is null;
insert into public.bank_kalimat (id, jenis, predikat, teks_ar, teks_id) values
  ('tanbih-1', 'tanbih', 'A', 'الحمد لله، نتيجتك في هذا النصف ممتازة تدعو إلى الفخر. حافظ على جدّك في الدراسة والعبادة وحسن خلقك، وكن قدوة حسنة لزملائك، وساعد من يحتاج منهم إلى المساعدة، ولا تقنع بما وصلت إليه. واصل حفظ القرآن الكريم وتدبّره، وحافظ على تواضعك.', 'Alhamdulillah, hasil belajarmu semester ini sangat membanggakan. Pertahankan kesungguhanmu dalam belajar, beribadah, dan berakhlak. Jadilah teladan bagi teman-temanmu, bantu mereka yang kesulitan, dan jangan cepat merasa puas. Teruslah menghafal dan mentadabburi Al-Qur''an, serta jagalah kerendahan hatimu.'),
  ('tanbih-2', 'tanbih', 'B', 'نتيجتك في هذا النصف جيدة، فاشكر الله عليها واجتهد في رفعها، ولا سيما في المواد التي يمكن أن تتحسن فيها درجتك. نظّم وقتك للمذاكرة والمراجعة بانضباط، وأكثر من السؤال لأساتذتك، وحافظ على همّتك لتكون في النصف القادم أفضل.', 'Hasil belajarmu semester ini baik. Syukuri dan tingkatkan lagi, terutama pada mata pelajaran yang nilainya masih bisa naik. Atur waktu belajar dan muraja''ah dengan disiplin, perbanyak bertanya kepada ustadz/ustadzah, dan jaga semangatmu agar semester depan lebih baik lagi.'),
  ('tanbih-3', 'tanbih', 'C', 'نتيجتك في هذا النصف لا بأس بها، ولكن هناك بعض المواد التي تحتاج إلى تحسين. قلّل من إضاعة الوقت، وراجع دروسك كل يوم، ولا تستحِ من السؤال إذا لم تفهم. وبالجد والاجتهاد تتحسن نتيجتك في النصف القادم إن شاء الله.', 'Hasil belajarmu semester ini lumayan, tetapi masih ada beberapa mata pelajaran yang perlu ditingkatkan. Kurangi waktu yang terbuang, ulangi pelajaran setiap hari, dan jangan malu bertanya bila belum paham. Dengan kesungguhan, insya Allah nilaimu akan lebih baik pada semester depan.'),
  ('tanbih-4', 'tanbih', 'D', 'نتيجتك في هذا النصف غير مرضية، وبعض المواد لم تبلغ المعيار. فعليك أن تكون أكثر اجتهادًا وجدية في الدراسة والعبادة، وأن تتابع الدروس باهتمام، وتؤدي واجباتك في وقتها، وتطلب التوجيه من أساتذتك، وأن تُثبت أنك لست كسولًا وأنك قادر على التغيير.', 'Hasil belajarmu semester ini belum memuaskan dan beberapa mata pelajaran masih di bawah KKM. Kamu harus lebih rajin dan serius dalam belajar dan beribadah. Ikuti pelajaran dengan sungguh-sungguh, kerjakan tugas tepat waktu, mintalah bimbingan ustadz/ustadzah, dan tunjukkan bahwa kamu tidak malas dan mampu berubah.'),
  ('tanbih-5', 'tanbih', 'E', 'نتيجتك في هذا النصف ضعيفة جدًّا وتحتاج إلى عناية خاصة. فعليك أن تغيّر طريقة دراستك وعاداتك من الآن: احضر كل الدروس، واترك الكسل، واحترم أساتذتك ووالديك، وأصلح عبادتك. وولي الفصل مستعد لإرشادك، فلا تتردد في طلب المساعدة، ونحن على ثقة بأنك قادر على النهوض.', 'Hasil belajarmu semester ini sangat memprihatinkan dan perlu perhatian khusus. Mulai sekarang ubahlah cara belajar dan kebiasaanmu: hadiri setiap pelajaran, tinggalkan rasa malas, hormati guru dan orang tua, serta perbaiki ibadahmu. Wali kelas siap membimbingmu, jangan ragu meminta bantuan. Kami yakin kamu bisa bangkit.')
on conflict (id) do update set predikat = excluded.predikat, teks_ar = excluded.teks_ar, teks_id = excluded.teks_id;

