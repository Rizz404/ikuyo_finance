# Arsitektur

## Gambaran umum

```mermaid
flowchart TB
    U[Pengguna] --> S[Screens]
    S --> B[BLoC / Cubit]
    B --> R[Repository]
    R --> DB[(ObjectBox)]
    WM[WorkManager, isolate terpisah] --> SCH[Scheduler]
    WM --> AB[Auto backup]
    SCH --> R
    AB --> DB
    B --> FX[open.er-api.com]
    B -. belum selesai .-> SA[Supabase Auth]
```

Backend sinkronisasi (`ikuyo-finance-cloud`) tidak dipanggil oleh aplikasi ini.

## Komponen

| Komponen | Tanggung jawab | Lokasi |
|---|---|---|
| Fitur | Satu folder per fitur: `bloc`, `models`, `repositories`, `screens`, `widgets`, `translations` | `lib/features/` |
| Scheduler | Membukukan jadwal transaksi otomatis | `lib/features/auto_transaction/services/` |
| Migrasi | Gerbang awal, salinan, konversi, pencocokan, pemulihan | `lib/features/data_migration/` |
| Periksa Data | Menemukan dan memperbaiki data bermasalah | `lib/features/data_check/` |
| Backup | Format 3.0.0, impor format lama, enkripsi, auto backup | `lib/features/backup/` |
| Dependency injection | Urutan pendaftaran `get_it` | `lib/di/` |
| Inti | Router, tema, locale, mata uang, ID, storage | `lib/core/` |
| Widget bersama | Komponen UI lintas fitur | `lib/shared/widgets/` |

Repository mengembalikan `TaskEither<Failure, Success<T>>` dari `fpdart`.

## Alur utama

### Start aplikasi

1. `main()` memuat `.env` dan menyiapkan layanan yang tidak menyentuh database.
2. Gerbang memeriksa versi data. Instalasi baru disiapkan langsung.
3. Data lama membuka layar migrasi, tanpa router, bloc, maupun scheduler.
4. Data berformat baru mendaftarkan database, repository, bloc, dan router dalam satu scope `get_it`, lalu scheduler dijalankan.

Pemulihan salinan membuang scope itu, mengganti file database, lalu mengulang gerbang.

### Transaksi otomatis

Scheduler berjalan saat aplikasi dibuka, saat kembali ke depan, dan lewat WorkManager tiap sekitar 15 menit (hanya Android).

1. Ambil grup yang jadwal berikutnya sudah tiba. Grup yang menunggu pilihan jadwal terlewat dilewati.
2. Untuk tiap jadwal, klaim jadwal, transaksi, dan log ditulis dalam satu write transaction.
3. ID transaksi diturunkan dari ID item dan waktu jadwal, sehingga jadwal yang sama tidak dibukukan dua kali.
4. Jadwal yang lebih tua dari 7 hari dicatat sebagai dilewati.
5. Satu notifikasi per grup. Mengetuknya membuka daftar grup otomatis.

### Data berubah

`AppDataSyncListener` di `lib/main.dart` menyegarkan bloc lain setelah transaksi, kategori, kurs, mata uang utama, atau impor backup berubah. Bloc tidak saling memanggil langsung.

## Struktur folder

```text
lib/
├── main.dart
├── core/          config, currency, id, locale, router, storage, theme, wrapper
├── di/
├── features/      asset, auth, auto_transaction, backup, budget, category,
│                  currency, data_check, data_migration, export, other,
│                  security, statistic, transaction
└── shared/
assets/            font, gambar, hasil gabungan terjemahan
test/              unit, widget, regression, fixtures
integration_test/  alur di perangkat
tools/             merge_translations.dart
```

## Data dan penyimpanan

| Data | Tempat |
|---|---|
| Data keuangan | ObjectBox, lihat [Database](DATABASE.md) |
| Tema, bahasa, mata uang utama, kurs, jadwal backup | `SharedPreferences` |
| Pengaturan kunci aplikasi, kunci auto backup, sesi Supabase | `flutter_secure_storage` |
| Salinan database, file backup, ekspor | File di perangkat |

## Layanan eksternal

| Layanan | Kegunaan | Jika gagal |
|---|---|---|
| `open.er-api.com` | Kurs, disimpan 12 jam | Kurs lama dipakai. Tanpa kurs sama sekali, total tampil per mata uang |
| Supabase Auth | Disiapkan untuk login | Tidak dikonfigurasi atau gagal init: aplikasi berjalan tanpa cloud |
| WorkManager | Scheduler dan auto backup | Scheduler tetap berjalan saat aplikasi dibuka |

## Keamanan

Lihat [SECURITY.md](../SECURITY.md).

## Batasan yang diketahui

- WorkManager tidak eksak dan bisa ditunda Doze. Exact alarm tidak dipakai; `AutoTransactionAlarmService` tinggal kerangka tanpa isi.
- Kunci file tidak cukup untuk mengunci antar isolate, sehingga migrasi dijaga juga oleh store ObjectBox di memori. Kalau pemiliknya mati tepat di tengah write transaction, percobaan ulang menggantung sampai proses ditutup.
- Dependency `google_sign_in` terpasang, tetapi tidak dipakai kode.

## Menjaga dokumen tetap sinkron

| Perubahan | Dokumen |
|---|---|
| Fitur atau batasan fitur | [PRD](PRD.md), [Panduan](GUIDE.md), [Changelog](../CHANGELOG.md) |
| Model, migrasi, format backup | [Database](DATABASE.md) |
| Layanan eksternal atau alur start | Dokumen ini, [README](../README.md) |
| Workflow CI | [Pengujian](TESTING.md), [Rilis](DEPLOYMENT.md) |
| Warna, font, komponen | [DESIGN.md](../DESIGN.md) |
