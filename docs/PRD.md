# Product Requirements Document

Daftar isi: [Status fitur](#status-fitur) · [Masalah](#masalah) · [Tujuan](#tujuan) · [Pemeriksaan terbuka](#pemeriksaan-terbuka) · [Detail fitur](#detail-fitur)

## Status fitur

Tanggal "Selesai" adalah tanggal fitur masuk riwayat `main`. "Selesai" berarti kodenya ada di `main`, belum tentu sudah dirilis atau dicoba di perangkat fisik.

| ID | Fitur | Prioritas | Status | Selesai | Catatan |
|---|---|---|---|---|---|
| F1 | Transaksi, aset, kategori | Tinggi | Selesai | 2025-11-30 | |
| F2 | Anggaran dengan realisasi | Tinggi | Selesai | 2026-11-08 | |
| F3 | Statistik | Sedang | Selesai | 2025-12-01 | |
| F4 | Transaksi otomatis | Tinggi | Selesai | 2026-03-11 | Latar belakang hanya Android |
| F5 | Backup dan restore terenkripsi | Tinggi | Selesai | 2026-11-14 | |
| F6 | Ekspor Excel | Sedang | Selesai | 2026-05-09 | |
| F7 | Kunci aplikasi | Sedang | Selesai | 2026-03-01 | |
| F8 | Mata uang per aset | Tinggi | Selesai | 2026-12-27 | Belum dirilis |
| F9 | Migrasi data dan Periksa Data | Tinggi | Selesai | 2026-12-27 | Belum dirilis, belum diuji dengan data nyata |
| F10 | Login | Sedang | Dikerjakan | | Hanya repository dan bloc |
| F11 | Sinkronisasi dengan `ikuyo-finance-cloud` | Sedang | Rencana | | Model data sudah disiapkan |
| F12 | Bantuan di dalam aplikasi | Rendah | Rencana | | Menu menampilkan "segera hadir" |

## Masalah

Pencatatan keuangan pribadi harus tetap bisa dilakukan tanpa internet, mencakup pengeluaran rutin yang melelahkan jika diketik ulang, dan tidak boleh kehilangan data saat aplikasi diperbarui atau HP diganti.

## Target pengguna

Orang yang mencatat keuangan sendiri di HP Android, dalam bahasa Indonesia atau Inggris, dengan satu atau beberapa mata uang.

## Tujuan

- Semua fitur pencatatan berjalan tanpa akun dan tanpa internet.
- Saldo aset sama sebelum dan sesudah pembaruan aplikasi.
- Data siap disinkronkan nanti tanpa migrasi kedua: nominal integer, ID huruf besar, dan penanda hapus.

## Kebutuhan non-fungsional

- Migrasi data bersifat semua atau tidak sama sekali.
- File backup otomatis selalu terenkripsi.
- Log tidak memuat nama, nominal, atau deskripsi.

## Di luar cakupan

- Transfer antar-aset (rumus saldonya disiapkan, fiturnya belum ada).
- Konversi massal nominal saat mengganti mata uang.
- Lampiran foto struk. Kolom `imagePath` ada di model, tetapi tidak ada isian di layar.
- Platform selain Android. Folder platform lain masih bawaan proyek Flutter dengan sedikit konfigurasi dan belum diverifikasi.

## Kriteria keberhasilan

- Migrasi salinan data nyata menghasilkan saldo yang sama untuk setiap aset.
- Pemilik mencoba hasilnya di HP dan tidak menemukan masalah sebelum rilis.

Keduanya belum terpenuhi.

## Pemeriksaan terbuka

Yang harus dicoba di HP sebelum rilis berikutnya:

- [ ] Ketik `12,50` dan `12.50` di aset USD, ubah aset bersaldo minus, dan kosongkan nominal saat mengubah transaksi (harus ditolak).
- [ ] Total tab Bulanan dan Kalender cocok dengan daftar Harian, juga setelah menambah dan menghapus transaksi.
- [ ] Aset IDR dan USD bersama: total bertanda "≈" dan tanggal kurs tampil. Pasang baru tanpa internet: total tampil per mata uang.
- [ ] Filter dan urutan menurut nominal, lalu ganti mata uang utama.
- [ ] Backup lalu pulihkan data campuran; saldo tiap aset sama.
- [ ] Notifikasi transaksi otomatis dan backup otomatis, juga setelah aplikasi ditutup semalam.
- [ ] Jeda grup otomatis, lanjutkan, dan pastikan jadwal selama jeda tidak tercatat.
- [ ] Ekspor Excel dibuka di HP: nominal bisa dijumlah, tanggal terbaca, transaksi tanpa aset ikut.
- [ ] Tema terang dan gelap, dan teks yang diperbesar.

Masalah yang diketahui dan belum dikerjakan:

- Backup yang disunting dengan saldo awal sangat besar masih diterima dan bisa meluap.
- Grup yang sedang dijeda dilewati tanpa pilihan kalau semua jadwal terlewat sebelum jedanya berumur kurang dari 7 hari.
- Setelah impor, layar jadwal terlewat tidak terbuka sendiri.
- Aset bersaldo minus tidak bisa disalin, dan saldo minus tidak bisa diketik di filter saldo.
- Membuka kembali aplikasi dari latar menghapus filter transaksi.
- Kontras placeholder dan nominal hijau di tema terang masih di bawah 4,5:1 (dari catatan lama).

## Keputusan yang masih terbuka

- `allowBackup` tidak diatur di manifest Android, sehingga bawaan Android berlaku untuk database dan salinannya. Perlu diputuskan sebelum rilis.

## Detail fitur

### F1. Transaksi, aset, kategori
- **Masalah:** pemasukan dan pengeluaran perlu tercatat per dompet dan per jenis.
- **Hasil:** CRUD ketiganya, pencarian, filter, salin transaksi dan aset, hapus massal aset dan kategori. Saldo dihitung dari saldo awal dan transaksi.
- **Batasan:** kategori hanya satu tingkat di bawah induk.
- **Bukti:** `b0219cc`, `47530d6`; `lib/features/transaction/`, `test/feature/soft_delete/`.

### F2. Anggaran dengan realisasi
- **Masalah:** pengguna ingin tahu sisa batas belanja per kategori.
- **Hasil:** anggaran dengan periode `monthly`, `weekly`, `yearly`, atau `custom`, beserta progresnya.
- **Batasan:** pengeluaran lintas mata uang hanya perkiraan.
- **Bukti:** `d7e6b5f`, `b8a37a9`; `lib/features/budget/repositories/budget_repository_impl.dart`.

### F3. Statistik
- **Masalah:** daftar transaksi tidak menunjukkan pola.
- **Hasil:** periode mingguan, bulanan, tahunan, atau rentang sendiri; diagram pie, bar, dan line; statistik per aset.
- **Batasan:** persentase disembunyikan kalau total tidak diketahui karena kurs belum ada.
- **Bukti:** `b652329`, `1534bb6`; `lib/features/statistic/`.

### F4. Transaksi otomatis
- **Masalah:** pengeluaran rutin harus diketik berulang.
- **Hasil:** grup berjadwal (`daily` dengan pilihan hari, `everyNDays`, `weekly`, `monthly`, `yearly`), jeda berjangka atau manual, log per jadwal, notifikasi.
- **Batasan:** maksimal 20 item aktif per grup dan 10 grup aktif pada jam yang sama; tanggal bulanan 1 sampai 28; jadwal lebih dari 7 hari dilewati; WorkManager tidak tepat waktu.
- **Bukti:** `fc843f9`, `eb5dfed`, `12bc6d8`; `lib/features/auto_transaction/`, `test/feature/auto_transaction/recurring_transaction_test.dart`.

### F5. Backup dan restore terenkripsi
- **Masalah:** data hanya ada di satu perangkat.
- **Hasil:** ekspor manual (terenkripsi, atau JSON polos atas pilihan pengguna), impor format lama dan 3.0.0, backup otomatis terenkripsi yang menyimpan 10 file terbaru.
- **Batasan:** file maksimal 32 MiB; passphrase minimal 8 karakter dan tidak bisa dipulihkan.
- **Bukti:** `9891645`, `a1742fc`, `ad9d705`; `lib/features/backup/`, `test/regression/backup_encryption_test.dart`.

### F6. Ekspor Excel
- **Masalah:** data perlu diolah di luar aplikasi.
- **Hasil:** file Excel dengan filter tanggal, aset, dan kategori.
- **Batasan:** mata uang yang berbeda tidak dijumlahkan.
- **Bukti:** `38bcf49`, `0137233`; `test/feature/export/`.

### F7. Kunci aplikasi
- **Masalah:** orang lain yang memegang HP tidak boleh melihat data keuangan.
- **Hasil:** biometrik, PIN 4 atau 6 digit, atau password, dengan pemicu dan jeda kunci yang bisa diatur.
- **Batasan:** hanya mengunci tampilan; database tidak dienkripsi.
- **Bukti:** `25837dc`, `7d03ed9`; `lib/features/security/`, `test/regression/security_lock_test.dart`.

### F8. Mata uang per aset
- **Masalah:** satu mata uang global salah untuk aset dalam mata uang lain.
- **Hasil:** 10 mata uang; nominal mengikuti aset; total dikonversi ke mata uang utama.
- **Batasan:** tidak ada kurs bawaan; mata uang aset terkunci setelah punya riwayat.
- **Bukti:** `cdaa5d0`; `test/feature/currency/`.

### F9. Migrasi data dan Periksa Data
- **Masalah:** data lama memakai `double` dan bisa berisi hal yang nanti ditolak server.
- **Hasil:** migrasi dengan salinan database dan pencocokan, lalu daftar data yang perlu diperbaiki. Aturannya ada di [Database](DATABASE.md).
- **Batasan:** hanya diuji dengan data buatan dan emulator (catatan lama, 2026-12-26).
- **Bukti:** `ad9d705`, `455264a`, `6d15e81`; `lib/features/data_migration/`, `test/feature/migration/`.

### F10. Login
- **Masalah:** sinkronisasi nanti membutuhkan identitas pengguna.
- **Hasil:** repository dan bloc untuk email dan Google. Layar masuk dan daftar hanya menampilkan judul.
- **Batasan:** tidak bisa dipakai pengguna.
- **Bukti:** `1c2a7fd`, `565f57a`; `lib/features/auth/`.
