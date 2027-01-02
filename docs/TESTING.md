# Pengujian

## Tes otomatis

```powershell
flutter analyze
flutter test
```

Tes memakai store ObjectBox sungguhan di folder sementara, sehingga butuh library native di `lib/`:

- Windows: `lib/objectbox.dll` (sudah ada di `.gitignore`).
- Linux: `lib/libobjectbox.so`.

Keduanya berasal dari rilis `objectbox-c` 5.0.0-rc. Langkah Linux yang lengkap ada di `.github/workflows/test.yml`.

| Folder | Isi |
|---|---|
| `test/core/` | Konversi nominal dan ID |
| `test/feature/` | Per fitur, termasuk migrasi, mata uang, dan penanda hapus |
| `test/regression/` | Bug yang pernah ditemukan dan kebijakan workflow rilis |
| `test/benchmark/` | Perhitungan progres anggaran |
| `test/fixtures/` | Database buatan dari v1.0.0, v1.1.0, dan v1.1.1 ([keterangan](../test/fixtures/migration/README.md)) |

Variabel opsional:

| Variabel | Kegunaan |
|---|---|
| `IKUYO_MIGRATION_DATA` | Folder data uji tambahan di luar repository |
| `IKUYO_RECORD_BASELINE` | Isi `1` untuk merekam ulang angka acuan mata uang |

## Tes di perangkat

```powershell
flutter test integration_test -d <device-id>
```

`integration_test/` berisi alur aset, kategori, anggaran, transaksi, statistik, transaksi otomatis, backup, ekspor, dan kunci aplikasi.

## CI

| Workflow | Pemicu | Isi |
|---|---|---|
| `test.yml` | Push ke `feat/**`, pull request ke `main` | Analyze dan test |
| `qa.yml` | Push ke `qa/herguri-*` | Analyze, test, dan satu APK bertanda tangan untuk QA |
| `release.yml` | Tag `v*.*.*` atau manual | Lihat [Rilis](DEPLOYMENT.md) |

## Hasil dari catatan lama

Angka berikut tidak dijalankan ulang saat dokumen ini ditulis.

- v1.1.1 (`0bcba32`): 991 test lulus dan `flutter analyze` bersih.
- 2026-12-26, emulator Android 14 (x86_64, kunci debug): peningkatan dari v1.0.0 sampai v1.1.1 dengan data buatan, migrasi 150.003 transaksi, pemulihan salinan, backup otomatis, jadwal terlewat, dan pergantian zona waktu.
- 2026-12-27: 4.800 operasi acak lintas mata uang cocok dengan hitungan terpisah. Perbaikan yang ditemukan belum dicoba di perangkat.

## Yang belum diuji

Perangkat fisik, data nyata, dan versi Android selain 14. Daftar pemeriksaan manual ada di [PRD](PRD.md#pemeriksaan-terbuka).
