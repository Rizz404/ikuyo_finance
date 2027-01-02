# Database

ObjectBox, satu database lokal per perangkat. Model tercatat di `lib/objectbox-model.json`.

Daftar isi: [Relasi](#relasi) · [Aturan data](#aturan-data) · [Mata uang](#mata-uang) · [Migrasi](#migrasi) · [Mata uang data lama](#mata-uang-data-lama) · [Data yang akan ditolak server](#data-yang-akan-ditolak-server) · [Backup](#backup)

## Relasi

```mermaid
erDiagram
    Asset ||--o{ Transaction : asset
    Category |o--o{ Transaction : category
    Category |o--o{ Category : parent
    Category |o--o{ Budget : category
    AutoTransactionGroup ||--o{ AutoTransactionItem : group
    AutoTransactionGroup ||--o{ AutoTransactionLog : group
    Asset |o--o{ AutoTransactionItem : asset
    Category |o--o{ AutoTransactionItem : category
```

| Entity | Isi pokok |
|---|---|
| `Asset` | Nama, jenis (`cash`, `bank`, `eWallet`, `stock`, `crypto`), `currency`, `openingBalanceMinor` |
| `Category` | Nama, jenis (`income`, `expense`), ikon, warna, induk |
| `Transaction` | `amountMinor`, `type`, `transactionDate`, `occurredOn`, `recurringItemUlid`, `scheduledFor` |
| `Budget` | `amountLimitMinor`, `currency`, periode, rentang tanggal |
| `AutoTransactionGroup` | Jadwal, jeda, `effectiveFrom`, `nextExecutedAt`, `nextScheduledFor`, `missedPending` |
| `AutoTransactionItem` | Salinan isi sendiri: aset, kategori, jenis, nominal, deskripsi |
| `AutoTransactionLog` | Hasil per jadwal: `success`, `partial`, `failed`, `skipped` |

Tiap entity punya `id` internal dan `ulid` unik (26 karakter Crockford base32 huruf besar).

## Aturan data

- Nominal disimpan sebagai integer dalam satuan terkecil. IDR, JPY, dan KRW memakai 0 desimal, lainnya 2. Batas nominal yang diterima aplikasi adalah 10^15.
- Saldo aset = saldo awal + pemasukan - pengeluaran dari transaksi yang belum dihapus. Saldo tidak disimpan. Mengedit saldo aset mengubah saldo awal, tidak membuat transaksi koreksi.
- Kolom `double` lama (`balance`, `amount`, `amountLimit`) dibekukan sebagai cadangan. Yang masih membaca atau menulisnya hanya kode migrasi dan backup.
- Penghapusan memakai `deletedAt`, kecuali log otomatis yang benar-benar dibuang.
- Aset dan kategori yang dipakai item otomatis tidak bisa dihapus, dan jenis kategorinya tidak bisa diubah.
- ID 18 kategori dan 9 aset bawaan bersifat tetap pada instalasi baru (`lib/core/id/seed_ids.dart`) dan tidak boleh berubah setelah dirilis.
- ID transaksi otomatis diturunkan dari ID item dan waktu jadwal (`lib/core/id/entity_id.dart`), mengikuti kontrak sync backend.

## Mata uang

- Nominal transaksi dan item otomatis selalu dalam mata uang asetnya. Memindahkannya ke aset bermata uang lain mewajibkan nominal baru.
- Transaksi tanpa aset memakai `legacyCurrency` dan hanya bisa dipindahkan ke aset bermata uang sama.
- Mata uang aset terkunci kalau pernah punya transaksi atau item otomatis, termasuk yang terhapus.
- Total dijumlah dalam integer per mata uang, baru dikonversi ke mata uang utama.

## Migrasi

Migrasi dari format v1.x berjalan sekali, di isolate pekerja, sebelum aplikasi dibuka.

1. `data.mdb` disalin ke file sementara, hash dicocokkan, lalu diberi nama bercap waktu. Salinan lama tidak ditimpa.
2. Data diperiksa tanpa diubah, lalu pengguna mengonfirmasi mata uang dan pembulatan.
3. Konversi nominal, mata uang, ID huruf besar, template item, saldo awal, dan versi data dilakukan dalam satu write transaction.
4. Sebelum commit, saldo tiap aset, jumlah baris, total nominal, arah transaksi, dan keunikan ID dicocokkan. Kalau berbeda, semua dibatalkan.
5. Versi data ditulis di database (sumber kebenaran) dan di file cermin di sampingnya. Tugas latar membaca file itu sebelum membuka database.

Migrasi tidak dijalankan dalam lima keadaan: mata uang belum dipilih, pembulatan ditolak, ID bentrok setelah dijadikan huruf besar, ada nominal yang tidak bisa dikonversi, atau pencocokan gagal.

Pembulatan mengikuti `toStringAsFixed`, yaitu nilai biner yang sebenarnya. Karena itu `7.585` menjadi `7,58` walaupun layar lama menampilkan `7,59`; saldo aset tetap.

Aplikasi hanya menyimpan salinan pra-migrasi yang pertama dan terbaru. Salinan yang dibuat sebelum pemulihan tidak dibuang otomatis.

## Mata uang data lama

Sumbernya penanda di database, lalu `SharedPreferences`. "Berdesimal" berarti ada saldo, nominal, atau batas anggaran yang bukan bilangan bulat.

| Tersimpan | Data berdesimal | Tampilan konfirmasi |
|---|---|---|
| Tidak ada atau IDR | Tidak | IDR dipilihkan |
| Tidak ada atau IDR | Ya | Tanpa pilihan awal, dengan peringatan |
| Selain IDR | Apa pun | Nilai tersimpan dipilihkan |

## Data yang akan ditolak server

Data disimpan apa adanya dan muncul di Periksa Data. Tidak ada yang dihapus, dipotong, atau dibalik tandanya secara otomatis.

| Kasus | Penanganan |
|---|---|
| Jenis transaksi beda dengan kategori | Pengguna memilih kategori atau jenis |
| Nominal nol atau negatif | Pengguna mengisi nominal atau menghapus |
| IDR berdesimal | Persetujuan pembulatan |
| Anggaran di kategori pemasukan | Pindahkan atau hapus |
| Anggaran tanpa kategori | Pilih kategori |
| Anggaran custom tanpa tanggal | Isi tanggal |
| Kategori lebih dari satu tingkat | Pilih induk baru |
| Jenis anak beda dengan induk | Perbaiki |
| Pemasukan tanpa kategori | Pengguna memastikan pemasukan, mengubah jadi pengeluaran, atau menunda |
| Transaksi tanpa aset | Pindahkan ke aset, hapus, atau biarkan. Tetap dihitung di statistik dan anggaran |
| Item otomatis tanpa isi | Disimpan nonaktif untuk dilengkapi |
| Nama lebih dari 100 atau deskripsi lebih dari 500 karakter | Pengguna mengedit |
| Interval hari lebih dari 365 | Diperlakukan 365 |
| Tanggal akhir grup sebelum mulai | Pengguna memperbaiki |
| Warna tidak valid, nominal di atas 10^15, ID bukan format ULID | Ditandai |

## Backup

- Backup 3.0.0 memakai nama kolom nominal baru, sehingga aplikasi lama gagal membacanya alih-alih salah menafsirkan. Isinya diperiksa penuh sebelum ditulis.
- Backup format lama tetap bisa diimpor, memakai konversi yang sama dengan migrasi.
- Format enkripsi dijelaskan di [SECURITY.md](../SECURITY.md).
