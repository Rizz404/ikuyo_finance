# Rencana tahap 4: menyesuaikan aplikasi dengan backend

Disetujui pada 25 Desember 2026. Titik awal: v1.1.1 (`0bcba32`), 991 test lulus, `flutter analyze` bersih.

Acuan: repo `ikuyo-finance-cloud`, yaitu `docs/tahapan.md`, `docs/keputusan.md`, `docs/skema-database.md`, `docs/api-sync.md`, dan `api/openapi.yaml`. Login dan sync **tidak** termasuk tahap ini.

**Selesai kalau:** migrasi salinan data nyata menghasilkan saldo yang sama untuk setiap aset (syarat `tahapan.md`), semua bagian di bawah lulus, dan sudah diuji di Android.

## Keputusan

| Topik | Keputusan |
|---|---|
| Rilis | **Tidak ada rilis** sampai semua bagian selesai dan diuji di Android |
| Edit saldo aset | Saldo awal yang menyesuaikan; tidak membuat transaksi koreksi |
| Ganti mata uang | Hanya mata uang utama untuk total; tidak ada konversi massal |
| Data yang akan ditolak server | Migrasi tetap jalan, datanya ditandai (pengecualian di bawah) |
| ID bawaan | Tetap untuk 18 kategori dan 9 aset, hanya instalasi baru |
| Kolom nominal | Integer memakai kolom baru. Kolom `double` lama tetap ada di model, minimal sampai satu rilis setelah migrasi. Tipenya tidak diubah dan tidak dihapus |
| Satu proses | Penyalinan database dan migrasi hanya dijalankan satu proses. Tugas latar yang mulai bersamaan berhenti tanpa membuka database |
| ID bentrok | Dua ID yang sama setelah dijadikan huruf besar membatalkan migrasi dan dilaporkan |
| Transaksi tanpa kategori | Pengguna memilih; kalau dikoreksi jadi pengeluaran, ditawarkan dua hasil saldo |
| Transaksi tanpa aset | Tetap dihitung di statistik dan anggaran |
| Jenis transaksi beda dengan kategori | Input baru ditolak; scheduler tetap membukukan template lama, lalu ditandai |
| Nama grup kosong saat item bertambah | Bagian 7: nama dan deskripsi tidak disentuh lagi; grup lama yang sudah kosong tetap hanya ditandai |
| Salinan database | Disimpan sampai pengguna menghapusnya |
| Data uji | Sembilan set kecil masuk `test/fixtures` (sekitar 1,3 MB); `large-idr` tetap di luar |
| Data nyata | Belum tersedia |

Migrasi **tidak dijalankan** hanya dalam lima keadaan: mata uang belum dipilih, pembulatan desimal ditolak, ID bentrok, ada nominal yang tidak bisa dikonversi, atau pencocokan gagal. Data tetap seperti semula, dan pengguna diberi tahu penyebabnya. Untuk nominal yang tidak bisa dikonversi, sebutkan data mana (jenis, nama atau deskripsi, ID, dan nilainya).

## Perubahan model

- Nominal: kolom integer baru di samping `balance`, `amount`, dan `amountLimit`. Kolom `double` dibekukan sebagai cadangan; baris baru berisi 0.
- Saldo: `saldo awal + pemasukan - pengeluaran`, hanya transaksi yang belum dihapus. Rumus transfer disiapkan.
- Saldo awal saat migrasi: `saldo lama - pengaruh semua transaksi`. Boleh negatif.
- Kolom baru lain: mata uang (aset, anggaran), penanda hapus, `occurredOn`, `isAdjustment`, ID item dan jadwal pada transaksi, `effectiveFrom` pada grup, isi template pada item, dan versi data.
- ID: 26 karakter Crockford base32 huruf besar.

## Aturan konversi

- Pembulatan mengikuti `toStringAsFixed(desimal)`. IDR, JPY, dan KRW memakai 0 desimal, lainnya 2. Yang dibulatkan adalah nilai biner yang sebenarnya (`6.475` menjadi `6,47`), dan titik tengah yang tepat menjauhi nol.
- Satu nilai di data uji masih berbeda dari layar: `7.585` tampil `7,59` tetapi menjadi `7,58`. Layar mengalikan dulu (`7.585 × 100` menjadi tepat `758,5`), sedangkan nilai binernya `7,58499999999999996`. Saldo aset tidak berubah.
- NaN, tak hingga, dan hasil di atas 2^53 tidak bisa dikonversi, sehingga migrasi tidak dijalankan. Hasil di atas 10^15 dikonversi tetapi ditandai karena ditolak server.
- Nominal dengan desimal berlebih (termasuk Rp1.500,50): tampilkan daftar, angka yang sekarang tampil, angka baru, dan selisih yang pindah ke saldo awal, lalu minta persetujuan. Saldo aset tidak berubah.
- ID bawaan: hash dari `ikuyo-seed-v1:<jenis>:<nama>`, ditulis sebagai daftar tetap di kode. **Tidak boleh berubah setelah dirilis.**
- ID transaksi otomatis: rumus di `api-sync.md`.

## Mata uang data lama

Sumbernya penanda di database (v1.1.1), lalu SharedPreferences. Sebelum v1.1.1, nilainya baru tersimpan kalau pengguna pernah mengganti mata uang; tanpa itu aplikasi menampilkan IDR. Jadi nilai kosong adalah keadaan normal.

"Berdesimal" berarti ada saldo, nominal, atau batas anggaran yang bukan bilangan bulat.

| Tersimpan | Data berdesimal | Tampilan konfirmasi |
|---|---|---|
| Tidak ada | Tidak | IDR dipilihkan |
| Tidak ada | Ya | Tanpa pilihan awal, dengan peringatan |
| IDR (penanda atau preferensi) | Tidak | IDR dipilihkan |
| IDR (penanda atau preferensi) | Ya | Tanpa pilihan awal, dengan peringatan. v1.1.1 bisa mengisi penanda IDR otomatis |
| Selain IDR | Apa pun | Nilai tersimpan dipilihkan |

Konfirmasi selalu diminta, disertai contoh saldo dan nominal. Sebelum dipilih, migrasi dan tugas latar tidak berjalan.

## Cara migrasi

### Hanya satu proses

Kunci file Dart (`RandomAccessFile.lock`) **tidak cukup**: di Linux dan Android beberapa isolate dalam satu proses bisa sama-sama mendapatkannya, dan tugas latar WorkManager berjalan sebagai isolate lain.

- Versi data dicatat di database (sumber kebenaran, ditulis dalam transaksi migrasi) dan di file kecil di samping database (cerminnya, ditulis setelah commit).
- Tugas latar membaca file itu **sebelum membuka database**. Kalau tidak ada atau masih lama, tugas berhenti. Tugas latar tidak pernah menyalin atau memigrasi.
- Hanya isolate UI yang menyalin dan memigrasi, dijaga store ObjectBox di memori (antar isolate; lepas sendiri kalau pemiliknya mati) dan kunci file (antar proses). Batasan yang diterima: kalau pemilik mati tepat di tengah transaksi tulis, percobaan ulang menggantung sampai proses ditutup; dua migrasi tetap tidak bisa berjalan bersamaan. Tugas latar dan pemulihan salinan memakai penjaga yang sama.
- Kalau aplikasi mati antara commit dan penulisan file, isolate UI memperbaiki cerminnya saat dibuka.

### Urutan

1. Pastikan versi data masih lama. Jangan jalankan apa pun yang menulis ke database (backfill arah transaksi, penanda mata uang, seeder, scheduler).
2. Salin `data.mdb` sebelum database dibuka: tulis ke file sementara, cocokkan hash, ganti nama dengan cap waktu. File lama tidak pernah ditimpa. Kalau gagal, berhenti.
3. Buka database, periksa data tanpa mengubahnya, lalu minta konfirmasi mata uang dan persetujuan pembulatan.
4. Konversi dalam **satu transaksi ObjectBox**: nominal, mata uang, ID huruf besar, jenis dan tanggal kosong (`createdAt`), template, saldo awal, dan versi data.
5. Sebelum commit, cocokkan saldo tiap aset, jumlah baris tiap jenis, total nominal per aset dan per arah, arah tiap transaksi, dan ID tanpa bentrok. Kalau berbeda, batalkan semuanya.
6. Setelah commit, tulis file versi data dan tampilkan laporan: saldo awal tiap aset, pembulatan, dan data yang perlu diperbaiki.

Aplikasi yang mati sebelum commit tidak meninggalkan perubahan. Sediakan tombol **Bagikan**, **Pulihkan**, dan **Hapus** untuk salinan database, dengan peringatan bahwa file tidak terenkripsi.

- **Konversi di luar isolate UI:** contoh, pemeriksaan, konversi (tetap satu transaksi, termasuk pencocokan), dan laporan berjalan di isolate pekerja ObjectBox. Selama itu tombol kembali diblokir.
- **Batas salinan:** hanya yang pertama dan yang terbaru dari salinan sebelum migrasi yang disimpan; yang di tengah dibuang setelah salinan baru terbukti bisa dibuka. Salinan sebelum pemulihan tidak dihitung dan tidak pernah dibuang otomatis, karena bisa memuat transaksi yang tidak ada di tempat lain; layar salinan menampilkan total ukuran semua salinan.
- **Pulihkan:** aplikasi ditutup dulu (scheduler ditunggu, database ditutup), database sekarang disimpan sebagai salinan, cermin versi dihapus, lalu `data.mdb` diganti dengan satu rename. Sesudahnya aplikasi masuk lewat gerbang awal, jadi layar migrasi muncul lagi. Preferensi mata uang sebelum migrasi pertama disimpan, supaya pilihan yang salah tidak ditawarkan lagi.

## Data yang akan ditolak server

Data disimpan apa adanya, muncul di daftar "perlu diperbaiki", dan nanti tidak dikirim sampai diperbaiki. Tidak ada yang dihapus, dipotong, atau dibalik tandanya secara otomatis.

| Kasus | Bisa terjadi | Penanganan |
|---|---|---|
| Jenis transaksi beda dengan kategori | Repository dan impor backup tidak memeriksanya | Pengguna memilih kategori atau jenis; tambah validasi |
| Nominal nol | Ganti mata uang membulatkan nominal kecil; pembulatan desimal | Pengguna mengisi nominal atau menghapus |
| Nominal negatif | Backup yang diedit | Sama |
| IDR berdesimal | Backup yang diedit atau penanda salah | Persetujuan pembulatan |
| Anggaran di kategori pemasukan | Bisa, juga di v1.1.1: jenis kategori masih bisa diubah | Pindahkan atau hapus; blokir perubahan jenis |
| Anggaran tanpa kategori | Data lama; sekarang dihitung sebagai semua pengeluaran | Pilih kategori |
| Anggaran custom tanpa tanggal | Data lama | Isi tanggal |
| Kategori lebih dari satu tingkat | Impor backup | Pilih induk baru |
| Jenis anak beda dengan induk | Tidak diperiksa saat membuat kategori | Perbaiki; tambah validasi |
| Kategori transaksi hilang | Data lama | Lihat "Transaksi tanpa kategori" |
| Transaksi tanpa aset | v1.0.0 membolehkan hapus aset yang dipakai | Lihat "Transaksi tanpa aset" |
| Item otomatis tanpa template | Bisa, juga di v1.1.1: transaksi template boleh dihapus | Disimpan nonaktif untuk dilengkapi |
| Nama lebih dari 100 karakter | Grup otomatis tanpa batas | Pengguna mengedit; tambah batas |
| Deskripsi lebih dari 500 karakter | Grup otomatis | Sama |
| Interval hari lebih dari 365 | Tidak dibatasi | Sudah diperlakukan 365; laporkan dan minta persetujuan |
| Tanggal akhir grup sebelum mulai | Tidak divalidasi | Pengguna memperbaiki |
| Warna tidak valid, nominal di atas 10^15, ID bukan format ULID | Kecil | Tandai dan tampilkan |

Ikon berupa path file lokal tidak menggagalkan migrasi; di tahap 5 dikirim kosong.

### Transaksi tanpa kategori

Di v1.0.0 dan v1.1.0, menghapus kategori mengosongkan kategori transaksinya, sehingga pengeluaran bisa terbaca sebagai pemasukan. Dari database lama, ini tidak bisa dibedakan dari pemasukan sungguhan.

- Tampilkan semua transaksi tanpa kategori yang tercatat sebagai pemasukan, apa pun versi asalnya.
- Pilihan: "Memang pemasukan", "Sebenarnya pengeluaran", atau "Nanti". Tidak ada yang dipilih otomatis.
- Untuk pengeluaran, tampilkan dua hasil sebelum dikonfirmasi: saldo tetap (saldo awal menyesuaikan), atau saldo berkurang dua kali nominal.
- Yang sudah dijawab tidak ditanyakan lagi.

### Transaksi tanpa aset

- Berlabel "Tanpa aset", tidak masuk saldo mana pun, tetapi tetap dihitung di statistik dan anggaran.
- Pilihan: pindahkan ke aset (bisa banyak sekaligus, saldo aset tetap), hapus, atau biarkan.
- Mata uang lama disimpan karena transaksi ini tidak punya aset.
- Backup format baru wajib memuatnya.
- Tidak dikirim ke server sebelum punya aset, sehingga statistik aplikasi bisa berbeda dari server. Beri keterangan di daftar.

## Bagian kerja

Urutannya 0 sampai 9; **0 sampai 8 selesai**. Tiap bagian satu commit atau lebih, dengan `flutter analyze` bersih dan semua test lulus. Test lama boleh disesuaikan, tidak boleh dilonggarkan.

### 0. Persiapan

- **Isi:** branch kerja, `flutter pub get --enforce-lockfile`, hasil test awal, data uji di `D:\kodingan\ikuyo-migration-data`.
- **Test:** semua test lama.
- **Selesai kalau:** hasil awal tercatat. **Sudah selesai** (991 lulus).

### 1. Fondasi

- **Isi:** fungsi murni untuk konversi nominal, batas server, ID huruf besar dan bentroknya, daftar ID bawaan, dan ID transaksi otomatis. Model, repository, dan perilaku aplikasi tidak berubah.
- **Test:** titik tengah, negatif, `0.1 + 0.2`, hasil nol, batas 10^15, NaN, tak hingga, bentrok ID, daftar ID terkunci, dan keempat contoh `api-sync.md`.
- **Selesai kalau:** semua test di atas lulus.

### 2. Pemeriksa data dan penutupan celah input

- **Isi:** pemeriksa yang hanya membaca, daftar data bermasalah, validasi baru (jenis kategori dan induk, jenis transaksi, panjang nama dan deskripsi grup, blokir ubah jenis kategori yang dipakai anggaran). Data uji kecil masuk `test/fixtures`; `*.mdb` sudah ditandai binary.
- **Test:** hasil pemeriksa sama dengan `anomalies` di `expected.json` pada salinan sementara; satu kasus per baris tabel.
- **Selesai kalau:** semua set cocok dan database tidak berubah setelah diperiksa.

### 3. Penanda hapus

- **Isi:** kolom `deletedAt`; hapus menjadi penanda, kecuali log otomatis. Daftar, statistik, anggaran, ekspor, scheduler, backup format lama, dan pengecekan "masih dipakai" mengabaikan data terhapus. Item dengan template terhapus dianggap tanpa template.
- **Test:** data terhapus tidak muncul di mana pun; saldo sama seperti perilaku sekarang.
- **Selesai kalau:** tiap fitur punya test untuk data terhapus.

### 4. Skema baru

- **Isi:** hanya menambah kolom. Kolom lama tidak diubah.
- **Test:** semua database v1.0.0 sampai v1.1.1 terbuka dan isinya utuh.
- **Selesai kalau:** `objectbox-model.json` hanya bertambah.

### 5. Mesin migrasi dan backup 3.0.0

- **Syarat sebelum mulai:** `data.mdb` buatan Windows terbukti terbuka di CI Linux. Dikerjakan setelah pemilik mengizinkan push.
- **Baris terhapus:** ikut dikonversi (nominal, mata uang, ID), tidak dihitung dalam saldo dan saldo awal, tetapi ikut dicocokkan. Nominal terhapus yang tidak bisa dikonversi dibiarkan kosong.
- **Letak:** dipasang di bagian 6. Mesin ada di `lib/features/data_migration/`, backup 3.0.0 di `lib/features/backup/`.
- **Untuk bagian 6:** panggil `isDataMigrated` di tugas latar sebelum membuka database; penjaga satu proses belum pulih kalau isolate pemiliknya mati tanpa melepasnya; salinan database belum punya batas jumlah selain yang isinya sama persis.
- **Impor 3.0.0:** isi file diperiksa penuh sebelum ditulis. Nominal integer hanya boleh kosong di baris terhapus. Grup berjadwal di luar rentang dinonaktifkan migrasi, ditandai, dan hanya diterima impor selama nonaktif.
- **Isi:** salinan database, pilihan mata uang, konversi, pencocokan, dan penjaga satu proses, **belum dipasang** ke aplikasi. Konversi data lama dipakai bersama oleh migrasi dan impor backup 1.x/2.x. Backup 3.0.0 memakai nama kolom nominal baru (aplikasi lama gagal membacanya, bukan salah menafsirkan) dan memuat data tanpa relasi.
- **Test:**
  - Semua set data uji: saldo sama dengan `expected.json` dalam satuan terkecil; jumlah data sama; isi dibandingkan per kolom; perubahan di luar daftar resmi gagal; laporan sama dengan `anomalies` (`0.3` IDR menjadi 0, jadi nominal tidak positif di `edge-idr` menjadi 3).
  - Kasus yang tidak ada di data uji dibuat di test.
  - Backup 3.0.0 bolak-balik; `backup.json` lama terimpor dengan saldo sama dan data yang tidak ada di file disebutkan.
  - Dihentikan saat menyalin, setelah menyalin, di tiap langkah, sebelum dan sesudah commit, termasuk proses yang dimatikan paksa dengan `large-idr`. Hasilnya seluruhnya lama atau seluruhnya baru; dijalankan ulang sama dengan tanpa gangguan; dijalankan ketiga kali tidak mengubah apa pun; salinan lama tidak tertimpa.
  - Dua pelaku bersamaan: hanya satu yang menyalin, tugas latar tidak membuka database.
  - ID bentrok dan nominal yang tidak bisa dikonversi membatalkan migrasi, menyebut datanya, dan tidak mengubah apa pun.
- **Selesai kalau:** semua lulus tanpa pengecualian.

### 6. Peralihan

- **Isi:** pasang migrasi saat aplikasi dibuka, sebelum hal lain; pindahkan `TransactionTypeBackfill` dan penanda mata uang ke dalam migrasi; tugas latar memakai penjaga versi; repository memakai nominal integer dan saldo terhitung; daftar aset diurutkan dan difilter menurut saldo terhitung; backup 3.0.0; seeder memakai ID tetap; ID baru huruf besar; tindakan untuk transaksi tanpa kategori dan tanpa aset; konfirmasi mata uang, pembulatan, laporan, dan pengelolaan salinan.
- **Jadwal yang terlewat:** selama menunggu migrasi, transaksi otomatis tidak berjalan. Jadwal yang lebih tua dari 7 hari tidak boleh dilewati diam-diam. Setelah migrasi, tampilkan daftarnya dan biarkan pengguna memilih mencatat atau melewatinya. Scheduler tidak memproses grup itu sebelum ada pilihan, dan pilihan yang belum dibuat tetap ada setelah aplikasi ditutup. Jadwal 7 hari terakhir berjalan seperti biasa.
- **Test:** saldo tiap aset sama sebelum dan sesudah; alur layar migrasi; tugas latar saat migrasi belum selesai; instalasi baru. Untuk jadwal terlewat: yang lebih tua dari 7 hari muncul dan tidak dibukukan otomatis; "catat" membukukannya sekali; "lewati" mencatat log tanpa transaksi; aplikasi ditutup sebelum memilih lalu dibuka lagi tetap menampilkannya.
- **Keputusan tambahan:** konversi massal dibuang sekarang (mata uang hanya bisa diganti selama belum ada nominal, sampai bagian 8). Grup dengan jadwal terlewat menunggu pilihan; jadwal yang lebih baru dicatat tepat setelahnya.
- **Daftar pemeriksaan kolom `double` lama:** yang masih membaca atau menulis `balance`, `amount`, dan `amountLimit` hanya `data_migration/services/legacy_converter.dart` dan `migration_verifier.dart` (migrasi), `backup/repositories/backup_repository_impl.dart` (impor backup lama), dan `backup/services/backup_v3_store.dart` (cadangan 3.0.0). Cara memeriksa ulang: beri `@Deprecated` sementara pada ketiga kolom dan aktifkan lint `deprecated_member_use_from_same_package`.
- **Untuk bagian 7:** salinan isi template di item tidak ikut berubah saat transaksi asalnya diubah; salin ulang dari transaksi sebelum relasinya dilepas.
- **Selesai kalau:** aplikasi berjalan penuh di atas data hasil migrasi semua set.
- **Sudah diuji (26 Desember 2026):** emulator Android 14 (x86_64, kunci debug), peningkatan dari v1.1.1 dengan data buatan: saldo, dimatikan paksa saat konversi 150.003 transaksi, tugas latar sebelum dan sesudah migrasi, jadwal terlewat, instalasi baru, dan `integration_test`. Perangkat fisik, data nyata, dan tugas backup otomatis belum diuji di Android.

### 7. Template transaksi otomatis terpisah

- **Isi:** item menyimpan aset, kategori, jenis, nominal, dan deskripsi sendiri; formulir langsung dengan "salin dari transaksi"; scheduler memakai ID tetap dan melewati jadwal yang ID-nya sudah ada, termasuk yang dihapus; `scheduledFor` tanpa zona waktu.
- **Test:** mengubah transaksi asal tidak mengubah template; jadwal yang diulang tidak menggandakan data.
- **Selesai kalau:** tidak ada lagi item yang bergantung pada transaksi. **Sudah selesai.**
- **Item:** `transaction` hanya dibaca migrasi dan impor backup lama. Relasinya dilepas setelah isinya disalin sekali lagi: saat migrasi, saat impor, dan sebelum jadwal dijalankan (untuk data yang dimigrasi oleh bagian 6). Aset dan kategori yang dipakai item tidak bisa dihapus, dan jenis kategorinya tidak bisa diubah, sama dengan server.
- **Jadwal:** grup menyimpan `nextScheduledFor` (kolom baru, teks tanpa zona) di samping `nextExecutedAt`. Setelah zona waktu berubah, tanggal dan jam jadwalnya tetap dan saat absolutnya digeser. Alarm ikut dijadwalkan ulang.
- **Tidak dicatat ulang:** jadwal dilewati kalau ID tetapnya sudah ada (juga yang terhapus), kalau lognya sudah berhasil (transaksi lama tanpa ID tetap), atau kalau lebih awal dari `effectiveFrom` (dicatat sebagai dilewati).
- **Jeda:** `effectiveFrom` sesudah jeda berjangka adalah akhir jedanya, bukan saat aplikasi dibuka.
- **Sudah diuji (26 Desember 2026):** emulator Android 14 (x86_64, kunci debug), data buatan: peningkatan dari v1.0.0, v1.1.0, dan v1.1.1; salah pilih IDR lalu dipulihkan dan dimigrasi sebagai USD; layar migrasi tetap bergerak pada 150.003 transaksi; kunci PIN sebelum layar migrasi; bagikan salinan; backup otomatis (file terenkripsi terbaca); jadwal terlewat, jam dimundurkan, pergantian zona waktu, tugas latar, dan Bahasa Indonesia. Perangkat fisik dan data nyata belum.

### 8. Mata uang per aset

- **Isi:** formulir dan tampilan mengikuti mata uang aset; total, statistik, dan anggaran dikonversi dan ditandai perkiraan; mata uang terkunci setelah ada riwayat; konversi massal dihapus.
- **Test:** satu mata uang menghasilkan angka yang sama persis seperti sebelumnya; campuran mata uang ditandai perkiraan.
- **Selesai kalau:** tidak ada tampilan yang memakai mata uang global untuk nominal aset. **Sudah selesai.**
- **Diperiksa ulang (27 Desember 2026):** 4.800 operasi acak lintas mata uang cocok dengan hitungan terpisah; backup, impor, migrasi, dan pemulihan data campuran cocok. Bug yang ditemukan di formulir, filter, tab Bulanan, dan jadwal terlewat sudah diperbaiki beserta test-nya. Perbaikan ini belum dicoba di perangkat.

#### Aturan

- Nominal transaksi dan item otomatis selalu dalam mata uang asetnya, termasuk jumlah desimalnya.
- Transaksi tanpa aset memakai `legacyCurrency`, dan hanya bisa dipindahkan ke aset bermata uang sama.
- Memindahkan transaksi atau item ke aset bermata uang lain mewajibkan nominal baru; angka lama tidak dipakai atau dikonversi.
- Mata uang aset terkunci kalau pernah punya transaksi atau item otomatis, termasuk yang terhapus (sama dengan `AssetHasHistory` di server). Mata uang anggaran bisa diganti bersama batas baru.
- Mengganti mata uang utama tidak mengubah nominal, aset, atau anggaran. Aset kosong (tanpa riwayat, saldo 0) hanya ikut berganti kalau pengguna menyetujui tawarannya.
- Total dijumlah dalam integer per mata uang, baru dikonversi. "≈" hanya kalau ada yang dikonversi.
- Tidak ada kurs bawaan. Tanpa kurs yang pernah berhasil diambil, total ditampilkan per mata uang dengan keterangan; tanggal kurs ditampilkan.
- Filter dan urutan nominal data campuran memakai nilai konversi ke mata uang utama. Tanpa kurs, daftar dikelompokkan per mata uang dan rentang nominal hanya berlaku untuk kelompok mata uang utama.
- Ekspor Excel menulis mata uang di tiap baris dan tidak menjumlahkan mata uang berbeda. Transaksi tanpa aset ikut, kecuali ekspor dibatasi per aset.
- Tugas latar membukukan dalam mata uang aset; notifikasi tidak memuat nominal.

#### Pemakaian mata uang

| Tempat | Mata uang |
|---|---|
| Saldo di daftar aset, formulir aset | Aset |
| Formulir transaksi, salin banyak, formulir item otomatis | Aset terpilih; utama sebelum aset dipilih |
| Baris transaksi, ubin grup dan item otomatis, perbaikan Periksa Data | Aset (tanpa aset: `legacyCurrency`) |
| Transaksi tanpa aset | `legacyCurrency` |
| Batas anggaran, formulir anggaran | Anggaran (baru: utama) |
| Pengeluaran anggaran | Dikonversi ke mata uang anggaran |
| Total harian, bulanan, kalender, statistik, statistik aset | Utama |
| Nilai filter dan urutan nominal (transaksi, aset, anggaran) | Utama |
| Ekspor Excel | Aset, per baris dan per blok total |
| Aset baru dan bawaan | Utama |
| Migrasi data, impor backup 1.x/2.x | Mata uang data lama |
| Backup 3.0.0 | Utama, `legacyCurrency`, dan mata uang tiap aset dan anggaran |

### 9. Dicoba di HP, lalu rilis

- **Isi:** pemilik mencoba hasilnya di HP dengan data baru. Data nyata tidak ada, dan emulator tidak dipakai lagi.
- **Selesai kalau:** pemilik sudah mencoba di HP dan tidak menemukan masalah. Baru setelah itu dirilis.

#### Yang dicoba di HP

- [ ] Nominal: ketik `12,50` dan `12.50` di aset USD, ubah aset bersaldo minus (tombol minus muncul di papan ketik), kosongkan nominal saat mengubah transaksi (harus ditolak).
- [ ] Tab Bulanan dan Kalender: totalnya cocok dengan daftar Harian, juga setelah menambah dan menghapus transaksi.
- [ ] Aset IDR dan USD bersama: total bertanda "≈" dan tanggal kurs tampil. Pasang baru tanpa internet: total tampil per mata uang.
- [ ] Filter dan urutan menurut nominal, lalu ganti mata uang utama.
- [ ] Backup lalu pulihkan data campuran; saldo tiap aset sama.
- [ ] Notifikasi transaksi otomatis dan backup otomatis, juga setelah aplikasi ditutup semalam.
- [ ] Jeda grup otomatis, lanjutkan, dan pastikan jadwal selama jeda tidak tercatat.
- [ ] Ekspor Excel dibuka di HP: nominal bisa dijumlah, tanggal terbaca, transaksi tanpa aset ikut.
- [ ] Tema terang dan gelap, dan teks yang diperbesar.

#### Sisa yang belum dikerjakan

- Backup yang disunting dengan saldo awal sangat besar masih diterima dan bisa meluap. Batas 10^15 tidak dipasang karena data migrasi yang sah bisa melebihinya.
- Grup yang sedang dijeda tetap dilewati tanpa pilihan kalau semua jadwal terlewat sebelum jedanya berumur kurang dari 7 hari.
- Setelah impor, layar jadwal terlewat dibuka dari layar transaksi otomatis atau saat aplikasi dibuka lagi, tidak terbuka sendiri.
- Aset bersaldo minus tidak bisa disalin, dan saldo minus tidak bisa diketik di filter saldo.
- Membuka kembali aplikasi dari latar menghapus filter transaksi (perilaku lama).
- Kontras placeholder dan nominal hijau di tema terang masih di bawah 4,5:1.
- `allowBackup` tidak diatur di manifest, jadi bawaan Android berlaku untuk database dan salinannya. Perlu diputuskan sebelum rilis.

## Risiko

| Risiko | Pencegahan |
|---|---|
| Migrasi mengubah saldo atau arah transaksi | Pencocokan berlapis, satu transaksi, salinan database |
| Saldo awal menyembunyikan selisih lama | Laporkan saldo awal tiap aset |
| Tugas latar membuka database saat migrasi | Cek file versi data sebelum membuka |
| Query lupa mengabaikan data terhapus | Test per fitur di bagian 3 |
| Tidak bisa turun versi setelah migrasi | Uji Android dan data nyata sebelum rilis; uninstall menghapus data |
| Mata uang salah pilih | Konfirmasi dengan contoh nominal; salinan database |
| Belum ada data nyata, dan tanpa rilis antara tidak ada temuan dari lapangan | Data uji buatan; minta backup atau data nyata sebelum bagian 9 |
| Transaksi otomatis lama tidak punya ID tetap, bisa ganda saat dua perangkat digabung | Dicatat untuk tahap 5 |
| Perubahan besar di bagian 6 | Bagian 1 sampai 5 sudah teruji lebih dulu |

## Yang belum diputuskan atau belum dicek

- Perilaku khusus Android baru dicek di emulator Android 14; perangkat fisik dan versi lain belum.
- `data.mdb` buatan Windows belum dicoba di CI Linux (syarat sebelum bagian 5).
