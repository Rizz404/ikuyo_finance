# Rilis

Yang dirilis hanya APK Android melalui GitHub Releases. Tidak ada server yang di-deploy dari repository ini.

## Prasyarat

Secret di GitHub Actions: `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `KEYSTORE_BASE64`, `KEYSTORE_PASSWORD`, `KEY_PASSWORD`, `KEY_ALIAS`.

Workflow menolak `.env` produksi yang berisi alamat lokal atau nilai contoh, serta APK yang tidak ditandatangani sertifikat rilis yang dikenal.

Sebelum rilis berikutnya, selesaikan [pemeriksaan terbuka](PRD.md#pemeriksaan-terbuka).

## Langkah rilis

1. Naikkan `version` di `pubspec.yaml`. Versi dan nomor build harus lebih besar dari tag sebelumnya. Perbarui juga `_releaseVersion` dan `_previousBuildNumber` di `test/regression/release_workflow_policy_test.dart`.
2. Buat dan push tag `vMAJOR.MINOR.PATCH` yang sama dengan versi itu. Workflow juga bisa dipicu manual, asalkan tagnya sudah ada di commit yang dibangun.
3. `release.yaml` memanggil `release-flutter.yaml` dari `Rizz404/platform-workflows` v0.15.0. Workflow itu mengecek format, menjalankan analyze dan test, membangun APK universal, `arm64-v8a`, `armeabi-v7a`, dan `x86_64`, memeriksa tanda tangan, package, versi, `minSdk`, dan isi `.env`, lalu membuat release **draft** beserta `SHA256SUMS`.
4. Unduh APK dari draft, periksa hash dan coba pasang.
5. Publikasikan draft secara manual.

Workflow tidak menimpa release yang sudah ada.

## Build lokal

```powershell
flutter build apk --release
```

Tanpa `android/key.properties`, build lokal memakai kunci debug. Jika `REQUIRE_RELEASE_SIGNING=true` (dipakai workflow rilis) atau `IKUYO_REQUIRE_RELEASE_SIGNING=true` (dipakai `qa.yml`), build gagal.

## Rollback

Selama release masih draft, cukup jangan dipublikasikan. Setelah publik, terbitkan versi patch baru. Android tidak memasang versi yang lebih rendah di atas versi baru, uninstall menghapus data, dan data hasil migrasi tidak bisa dibaca aplikasi lama. Karena itu backup pengguna adalah satu-satunya jalan pemulihan di luar salinan database di dalam aplikasi.
