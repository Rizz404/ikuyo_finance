# Keputusan teknis

## D01. Data lokal sebagai sumber utama, cloud opsional
- Tanggal: 2026-07-22
- Status: Diterima

**Konteks:** aplikasi memakai ObjectBox sejak awal dan menyiapkan Supabase untuk auth.

**Pilihan:** mewajibkan cloud, atau berjalan penuh tanpa cloud.

**Keputusan:** UI membaca ObjectBox. Supabase yang kosong atau gagal init tidak menghentikan aplikasi.

**Alasan:** pencatatan harus tetap bisa dilakukan saat cloud tidak terjangkau.

**Konsekuensi:** bisa dipakai tanpa akun; data terikat pada satu perangkat sampai sinkronisasi dibuat.

**Bukti:** `838b66d`, `7e5c2eb`; `lib/di/commons.dart`.

## D02. Transaksi otomatis dan auto backup hanya memakai WorkManager
- Tanggal: 2026-11-08
- Status: Diterima

**Konteks:** penjadwalan exact alarm sempat ditambahkan untuk ketepatan waktu.

**Pilihan:** exact alarm, atau WorkManager yang tidak eksak.

**Keputusan:** exact alarm dihapus; transaksi otomatis juga dijalankan saat aplikasi dibuka atau kembali ke depan.

**Alasan:** menurut catatan di `AutoBackupService`, jalur exact alarm tidak pernah menjalankan backup dan membuat startup crash.

**Konsekuensi:** tanpa izin exact alarm; waktu eksekusi bisa tertunda.

**Bukti:** `e4dda92`, `cd2cc18`, `40c2046`; `lib/features/backup/services/auto_backup_service.dart`.

## D03. Backup dienkripsi dengan passphrase pengguna
- Tanggal: 2026-11-14
- Status: Diterima

**Konteks:** backup JSON polos memuat seluruh data keuangan.

**Pilihan:** JSON polos, kunci yang terikat perangkat, atau kunci dari passphrase.

**Keputusan:** Argon2id dan AES-256-GCM. Backup otomatis menyimpan kunci turunan, bukan passphrase. Ekspor polos hanya atas pilihan pengguna.

**Alasan:** ditulis belakangan dari desain: file harus bisa dipulihkan di perangkat lain tanpa terbaca oleh pemegang file.

**Konsekuensi:** passphrase yang lupa berarti backup tidak bisa dibuka.

**Bukti:** `9891645`, `a1742fc`; `lib/features/backup/services/backup_crypto.dart`.

## D04. Nominal integer dan saldo dihitung dari transaksi
- Tanggal: 2026-12-25
- Status: Diterima

**Konteks:** nominal disimpan sebagai `double` dan saldo aset diubah setiap kali transaksi berubah. Backend memakai aturan yang berbeda.

**Pilihan:** tetap `double` dengan saldo tersimpan, atau integer dalam satuan terkecil dengan saldo terhitung.

**Keputusan:** kolom integer baru, saldo awal ditambah transaksi. Kolom lama dibekukan, tidak dihapus.

**Alasan:** menyesuaikan model data dengan backend sebelum sinkronisasi dibuat.

**Konsekuensi:** saldo tidak bisa meleset dari transaksi; butuh migrasi data dan kolom ganda untuk sementara.

**Bukti:** `fb2090f`, `38d4005`, `47530d6`; `lib/features/asset/services/asset_balance.dart`.

## D05. Migrasi dalam satu transaksi dengan salinan dan pencocokan
- Tanggal: 2026-12-26
- Status: Diterima

**Konteks:** konversi menyentuh semua data keuangan dan tidak bisa turun versi.

**Pilihan:** konversi bertahap saat data dibaca, atau sekaligus sebelum aplikasi dibuka.

**Keputusan:** salin database, konversi dalam satu write transaction, cocokkan saldo sebelum commit, dan batalkan semua jika berbeda.

**Alasan:** saldo tidak boleh berubah diam-diam.

**Konsekuensi:** ada layar khusus dan penjaga satu proses; pengguna harus menjawab konfirmasi sebelum bisa memakai aplikasi.

**Bukti:** `ad9d705`, `455264a`, `baa96b6`; `lib/features/data_migration/`.

## D06. Item otomatis punya isi sendiri dan ID transaksi tetap
- Tanggal: 2026-12-26
- Status: Diterima

**Konteks:** item menunjuk ke sebuah transaksi sebagai template, sehingga mengubah atau menghapusnya ikut mengubah jadwal.

**Pilihan:** tetap memakai referensi, atau menyalin isi ke item.

**Keputusan:** item menyimpan isinya sendiri, dan ID transaksi diturunkan dari item serta waktu jadwal.

**Alasan:** template tidak boleh berubah tanpa disengaja, dan server menolak ID yang tidak sesuai rumus.

**Konsekuensi:** jadwal yang diulang tidak menggandakan data; transaksi otomatis lama tidak punya ID tetap.

**Bukti:** `12bc6d8`; `lib/core/id/entity_id.dart`.

## D07. Mata uang per aset tanpa konversi massal
- Tanggal: 2026-12-26
- Status: Diterima

**Konteks:** satu mata uang global dan konversi massal mengubah angka yang sudah tercatat.

**Pilihan:** tetap konversi massal, atau menyimpan nominal dalam mata uang aset.

**Keputusan:** nominal tidak pernah dikonversi di penyimpanan; konversi hanya untuk tampilan total.

**Alasan:** ditulis belakangan dari desain: data tercatat tetap utuh walaupun kurs berubah.

**Konsekuensi:** total lintas mata uang hanya perkiraan dan bergantung pada kurs yang pernah diambil.

**Bukti:** `cdaa5d0`; `lib/core/currency/`.
