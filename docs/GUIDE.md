# Panduan pemakaian

Panduan ini menjelaskan aplikasi di `main`. Versi rilis 1.1.1 belum punya migrasi data, Periksa Data, dan mata uang per aset.

## Memulai

Aplikasi baru sudah berisi 18 kategori dan 9 aset contoh. Ubah atau hapus sesuai kebutuhan. Akun tidak diperlukan.

Navigasi bawah berisi Transaksi, Statistik, Aset, dan Lainnya. Menu Lainnya membuka pengaturan, kategori, anggaran, keamanan, backup, transaksi otomatis, ekspor, dan Periksa Data.

## Mencatat transaksi

Pilih jenis, aset, kategori, nominal, dan tanggal. Nominal mengikuti mata uang aset, dan desimal bisa diketik dengan koma atau titik. Transaksi lama bisa disalin satu per satu atau banyak sekaligus.

## Aset dan mata uang

Tiap aset punya mata uang sendiri. Mata uang tidak bisa diganti setelah aset punya riwayat. Mengubah saldo aset menyesuaikan saldo awalnya. Total lintas mata uang bertanda "≈" karena memakai kurs perkiraan.

## Transaksi otomatis

1. Buat grup dan tentukan jadwalnya.
2. Tambahkan item (aset, kategori, nominal, deskripsi), atau salin dari transaksi yang ada.
3. Grup bisa dijeda sementara atau sampai dilanjutkan.

Jadwal di latar belakang bisa terlambat karena aturan hemat baterai Android. Jadwal yang terlewat lebih dari 7 hari tidak dicatat. Setelah migrasi, impor, atau pemulihan, aplikasi menanyakan apakah jadwal itu dicatat atau dilewati.

## Backup dan restore

- **Ekspor manual:** isi passphrase minimal 8 karakter. Ekspor tanpa enkripsi tersedia, tetapi filenya bisa dibaca siapa saja.
- **Backup otomatis:** atur passphrase dan jadwal. File `.ikuyo` ditulis ke subfolder `Auto Backup`, dan 10 yang terbaru disimpan.
- **Impor:** mengganti data yang ada.

Passphrase tidak disimpan dan tidak bisa dipulihkan.

## Pembaruan dari versi lama

Saat pertama dibuka setelah pembaruan:

1. Konfirmasi mata uang data lama.
2. Setujui pembulatan jika ada nominal dengan desimal berlebih.
3. Baca laporan, lalu buka Periksa Data jika ada yang perlu diperbaiki.

Salinan database sebelum migrasi bisa dibagikan, dipulihkan, atau dihapus dari layar salinan. Salinan itu **tidak terenkripsi**. Aplikasi versi lama tidak bisa membaca data yang sudah dimigrasi, dan uninstall menghapus semua data, jadi buat backup lebih dulu.

## Pemecahan masalah

| Gejala | Yang bisa dilakukan |
|---|---|
| Total tampil terpisah per mata uang | Kurs belum pernah berhasil diambil. Sambungkan internet lalu buka lagi aplikasi |
| Backup otomatis tidak muncul | Pastikan passphrase sudah diatur dan ruang penyimpanan cukup |
| Migrasi tidak berjalan | Layar menyebut penyebabnya. Data lama tidak diubah |
