# Changelog

## Belum dirilis

Ada di `main` sejak 2026-12-27, versi aplikasi belum dinaikkan.

### Ditambahkan
- Mata uang per aset dan per anggaran. Total lintas mata uang dikonversi dan ditandai perkiraan.
- Migrasi data saat aplikasi pertama dibuka: konfirmasi mata uang, persetujuan pembulatan, laporan, dan salinan database yang bisa dibagikan, dipulihkan, atau dihapus.
- Layar Periksa Data, termasuk perbaikan pemasukan tanpa kategori dan transaksi tanpa aset.
- Layar untuk memilih mencatat atau melewati jadwal otomatis yang terlewat lebih dari 7 hari setelah migrasi, impor, atau pemulihan.
- Format backup 3.0.0.

### Diubah
- Nominal disimpan sebagai bilangan bulat, dan saldo aset dihitung dari saldo awal dan transaksi.
- Data yang dihapus ditandai, tidak langsung dibuang (kecuali log transaksi otomatis).
- Item transaksi otomatis menyimpan isinya sendiri, tidak lagi menunjuk ke transaksi lain.
- Konversi massal saat ganti mata uang dihapus.
- Ekspor Excel menulis angka dan tanggal sebagai sel asli, beserta mata uang per baris.

### Diperbaiki
- Total tab Bulanan menghitung semua transaksi setahun.
- Filter nominal, isian desimal, validasi nominal kosong, dan aset bersaldo minus.
- Tampilan pada layar sempit, teks besar, dan kontras teks di kedua tema.
- Teks, notifikasi, dan tanggal mengikuti bahasa aplikasi.

### Keamanan
- Nama, nominal, dan deskripsi tidak lagi masuk log.
- File backup yang rusak ditolak sebelum ada data yang ditulis.

## 1.1.1 - 2026-11-14

### Ditambahkan
- Backup manual dan otomatis terenkripsi dengan passphrase.
- Realisasi anggaran dan menu anggaran.
- Transaksi otomatis berjalan juga di latar belakang.

### Diperbaiki
- Arah transaksi disimpan eksplisit, sehingga pengeluaran tidak berubah menjadi pemasukan.
- Data yang masih dipakai tidak bisa dihapus.
- Impor backup bersifat atomik dan menolak relasi yang menggantung.
- Jadwal otomatis tidak dibukukan dua kali, dan mengedit item tidak menggandakannya.
- Daftar aset, kategori, dan anggaran memuat semua halaman.

### Keamanan
- PIN dan password di-hash dengan PBKDF2 bersalt.
- Kunci aplikasi gagal tertutup jika pengaturannya tidak terbaca.
- Log konsol dan event bloc dimatikan pada build rilis.
- Izin media Android yang tidak dipakai dihapus.

## 1.1.0 - 2026-07-22

### Ditambahkan
- Statistik per aset.

### Diubah
- Aplikasi tetap berjalan saat Supabase tidak bisa dijangkau.

### Diperbaiki
- Balapan antara biometrik dan PIN di layar kunci.
- Teks Indonesia yang masih tertanam di kode.

### Dihapus
- Penjadwalan transaksi otomatis dengan exact alarm.

## 1.0.0 - 2026-05-12

Rilis pertama. Dikembangkan sejak November 2025.

### Ditambahkan
- Transaksi, aset, kategori, anggaran, statistik, dan pencarian (2025-11 sampai 2025-12).
- Backup dan restore JSON (2025-12).
- Bahasa Indonesia dan Inggris, kunci aplikasi, serta kurs mata uang (2026-02 sampai 2026-03).
- Transaksi otomatis, backup otomatis, dan hapus massal (2026-03).
- Ekspor Excel dan workflow rilis APK (2026-05).
