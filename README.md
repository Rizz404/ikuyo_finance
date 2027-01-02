# Ikuyo Finance

Aplikasi Flutter untuk mencatat keuangan pribadi: transaksi, aset, kategori, anggaran, dan transaksi berulang. Data disimpan di perangkat, sehingga aplikasi bisa dipakai tanpa akun.

## Lokal dan cloud

| Bagian | Keadaan sekarang |
|---|---|
| Semua data keuangan dan semua fitur di bawah | Lokal, di database ObjectBox pada perangkat |
| Kurs mata uang | Diambil dari `open.er-api.com`, lalu disimpan di perangkat |
| Login (Supabase Auth) | Belum selesai. Kode repository dan bloc ada, tetapi layar masuk dan daftar masih kosong dan tidak ada tombol menuju ke sana |
| Sinkronisasi antarperangkat | Belum ada di aplikasi. Backend dikerjakan di repository terpisah, `ikuyo-finance-cloud` |

Aplikasi saat ini tidak mengirim data keuangan ke server mana pun. Nilai `SUPABASE_URL` dan `SUPABASE_ANON_KEY` boleh kosong.

## Fitur utama

- Transaksi pemasukan dan pengeluaran dengan tampilan harian, kalender, dan bulanan, pencarian, filter, serta salin banyak sekaligus.
- Aset (kas, bank, e-wallet, saham, kripto) dengan mata uang masing-masing. Total lintas mata uang ditandai sebagai perkiraan.
- Kategori bertingkat satu dan anggaran mingguan, bulanan, tahunan, atau rentang tertentu.
- Transaksi otomatis berjadwal dengan jeda, riwayat eksekusi, dan notifikasi.
- Statistik, ekspor Excel, serta backup terenkripsi (manual dan otomatis).
- Kunci aplikasi dengan biometrik, PIN, atau password. Tema terang dan gelap, bahasa Indonesia dan Inggris.

## Tech stack

| Bagian | Teknologi |
|---|---|
| Aplikasi | Flutter, Dart `^3.9.0` |
| State dan navigasi | `flutter_bloc`, `go_router` |
| Database | ObjectBox |
| Dependency injection dan error | `get_it`, `fpdart` |
| Tugas latar dan notifikasi | `workmanager`, `flutter_local_notifications` |
| Kriptografi | `cryptography` (Argon2id, AES-256-GCM) |
| Auth (belum selesai) | `supabase_flutter` |
| CI | GitHub Actions |

## Cara kerja

```mermaid
flowchart LR
    UI[Screens] --> B[BLoC / Cubit] --> R[Repository] --> DB[(ObjectBox)]
    W[WorkManager] --> S[Scheduler dan auto backup] --> DB
    B --> K[Kurs: open.er-api.com]
    B -. belum selesai .-> A[Supabase Auth]
```

Rinciannya ada di [Arsitektur](docs/ARCHITECTURE.md).

## Memulai

### Prasyarat

- Flutter 3.44.5 (versi yang dipakai CI).
- Perangkat atau emulator Android. Hanya Android yang dirilis dan diuji.

### Instalasi

```powershell
Copy-Item .env.example .env
flutter pub get
```

File `.env` wajib ada karena dimuat sebagai asset. Isinya boleh kosong seperti di `.env.example`.

### Menjalankan

```powershell
flutter run
```

Setelah mengubah model ObjectBox atau file terjemahan:

```powershell
dart run build_runner build --delete-conflicting-outputs
dart run tools/merge_translations.dart
```

## Pengujian

```powershell
flutter analyze
flutter test
```

`flutter test` membutuhkan library native ObjectBox di folder `lib/`. Lihat [Pengujian](docs/TESTING.md).

## Dokumentasi

| Dokumen | Dibaca saat |
|---|---|
| [Panduan pemakaian](docs/GUIDE.md) | Ingin memakai aplikasi, backup, atau memahami migrasi data |
| [PRD](docs/PRD.md) | Mengecek status fitur dan batasannya |
| [Arsitektur](docs/ARCHITECTURE.md) | Mengubah kode |
| [Database](docs/DATABASE.md) | Mengubah model, migrasi, atau format backup |
| [Pengujian](docs/TESTING.md) | Menjalankan tes dan pemeriksaan manual |
| [Rilis](docs/DEPLOYMENT.md) | Membuat APK rilis |
| [Studi kasus](docs/CASE-STUDY.md) | Ringkasan tantangan teknis |
| [Keputusan teknis](docs/DECISIONS.md) | Alasan pilihan teknis |
| [Desain](DESIGN.md) | Warna, tipografi, dan komponen |
| [Keamanan](SECURITY.md) | Perlindungan data dan pelaporan celah |
| [Changelog](CHANGELOG.md) | Perubahan per versi |

## Status

Aktif dikembangkan. Versi di `pubspec.yaml` masih `1.1.1+3`. Perubahan besar sesudah v1.1.1 (migrasi data, mata uang per aset) sudah ada di `main` tetapi **belum dirilis**, karena masih menunggu uji di HP. Lihat [PRD](docs/PRD.md#pemeriksaan-terbuka).
