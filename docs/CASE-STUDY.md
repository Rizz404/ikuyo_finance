# Studi kasus: Ikuyo Finance

## Ringkasan

Aplikasi keuangan pribadi offline-first dengan Flutter dan ObjectBox, dengan transaksi berjadwal, backup terenkripsi, dan banyak mata uang. Tiga versi sudah diberi tag (v1.0.0, v1.1.0, v1.1.1); persiapan data untuk sinkronisasi sudah ada di `main`, belum dirilis.

## Latar belakang

Data keuangan harus bisa dicatat tanpa internet. Saat backend sinkronisasi mulai dirancang di repository terpisah, model data lama (nominal `double`, saldo tersimpan) perlu diubah tanpa mengubah saldo pengguna.

## Peranku

Solo developer: rancangan, aplikasi, tes, dan pipeline rilis.

## Tantangan dan solusi

### Mengubah format data tanpa mengubah saldo

**Masalah:** nominal `double` harus menjadi integer, dan saldo harus dihitung dari transaksi. Data lama juga bisa berisi relasi hilang dan nominal yang ditolak server.

**Solusi:** salinan database, konversi dalam satu write transaction, pencocokan saldo sebelum commit, dan tes dengan database buatan dari tiap versi lama, termasuk proses yang dimatikan paksa.

**Hasil:** kegagalan sebelum commit tidak meninggalkan perubahan. Terbukti pada data buatan; data nyata belum diuji.

**Bukti:** `ad9d705`, `f3d72d5`; `lib/features/data_migration/`, `test/feature/migration/migration_interruption_test.dart`.

### Jadwal yang tidak boleh dibukukan dua kali

**Masalah:** scheduler dipicu dari aplikasi dan dari isolate WorkManager, sehingga dua run bisa memproses jadwal yang sama.

**Solusi:** satu run per isolate, klaim jadwal dan pembukuan dalam satu write transaction, lalu ID transaksi tetap per item dan jadwal.

**Hasil:** jadwal yang diulang dilewati, juga jika transaksinya sudah dihapus pengguna.

**Bukti:** `cb9b0fb`, `39d486d`, `12bc6d8`; `test/regression/auto_transaction_scheduler_test.dart`.

### Backup yang aman dipulihkan

**Masalah:** impor bisa meninggalkan data setengah jadi, dan file backup berasal dari luar aplikasi.

**Solusi:** validasi dan penulisan atomik, penolakan relasi menggantung, enkripsi berpassphrase, parameter KDF yang dikunci, batas ukuran 32 MiB, dan parsing di luar isolate UI.

**Hasil:** file rusak ditolak sebelum data diganti.

**Bukti:** `601e28e`, `c51c74e`, `9891645`, `1a90a9b`, `90d4ad1`, `8150a31`.

### Pengeluaran yang terbaca sebagai pemasukan

**Masalah:** arah transaksi diturunkan dari kategori, sehingga transaksi tanpa kategori dianggap pemasukan.

**Solusi:** arah disimpan eksplisit, data yang masih dipakai tidak bisa dihapus, dan data lama yang ambigu ditanyakan ke pengguna lewat Periksa Data.

**Hasil:** data baru tidak lagi bergantung pada kategori untuk arah transaksi.

**Bukti:** `f5f1203`, `dccb154`, `b5011e2`, `6d15e81`.

## Hasil

Tiga versi bertag dengan pipeline APK bertanda tangan, dan aplikasi yang berfungsi penuh tanpa akun.

## Langkah berikutnya

Uji di HP, rilis perubahan format data, lalu login dan sinkronisasi dengan backend.
