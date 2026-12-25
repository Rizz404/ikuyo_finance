# Data uji migrasi Ikuyo Finance

Semua data di sini **buatan**, bukan data pengguna. Dibuat pada 25 Desember 2026 di Windows dengan kode asli tiap versi (tag `v1.0.0`, `v1.1.0`, `v1.1.1`).

## Isi

`<versi>/<skenario>/`

| File | Isi |
|---|---|
| `db/data.mdb` | Database ObjectBox. Salin ke folder sementara sebelum dibuka, jangan dibuka langsung |
| `backup.json` | Hasil ekspor aplikasi versi itu |
| `expected.json` | Mata uang, saldo tiap aset, jumlah data, dan jumlah kasus bermasalah sebelum migrasi |

| Skenario | Isi |
|---|---|
| `normal-idr`, `normal-usd` | Pemakaian wajar lewat repository aplikasi, termasuk saldo yang diketik ulang |
| `edge-idr` | Data yang melanggar aturan server; sebagian ditulis langsung ke database |
| `large-idr` | 10.000 transaksi, hanya v1.1.1 |

## Yang perlu diingat

- Sebelum v1.1.1, mata uang tidak ada di database maupun backup, hanya di SharedPreferences. Ambil dari `expected.json`.
- `backup.json` **tidak lengkap** kalau ada relasi yang hilang. Di `edge-idr`, satu transaksi, satu anggaran, dan satu item otomatis tidak ikut diekspor.
- Di v1.0.0 dan v1.1.0, menghapus kategori mengosongkan kategori pada transaksinya. Pengeluaran itu lalu dianggap pemasukan oleh backfill v1.1.1, walau angka saldo tersimpan tetap benar.
- v1.0.0 dibuat dengan `pubspec.lock` yang disesuaikan ke Flutter saat ini. Versi ObjectBox tetap 5.0.2.
- Belum mencakup perilaku khusus Android.
