# Keamanan

## Versi yang didukung

Hanya versi rilis terbaru dan `main`.

## Melaporkan celah

Gunakan **Report a vulnerability** di tab Security repository GitHub ini. Jika tombol itu tidak tersedia, buka issue berisi permintaan kontak saja, tanpa rincian celah. Jangan sertakan data keuangan asli.

Ini proyek satu orang, jadi tidak ada jaminan waktu tanggapan.

## Perlindungan data

- Data keuangan tersimpan di perangkat dan tidak dikirim ke server.
- Kunci aplikasi mendukung biometrik, PIN, dan password. PIN dan password disimpan sebagai hash PBKDF2-SHA256 bersalt di secure storage.
- Backup terenkripsi memakai Argon2id (19 MiB, 2 iterasi) dan AES-256-GCM, dengan header ikut diautentikasi.
- Log rilis tidak mencetak ke konsol, dan log tidak memuat nama, nominal, atau deskripsi.

## Yang tidak dilindungi

- Database ObjectBox dan salinannya **tidak terenkripsi**. Kunci aplikasi hanya mengunci tampilan.
- Ekspor Excel dan ekspor backup tanpa passphrase berupa file polos.
- `allowBackup` tidak diatur di manifest, sehingga backup bawaan Android bisa mencakup database.
- Aplikasi meminta izin `MANAGE_EXTERNAL_STORAGE` untuk folder ekspor pilihan pengguna.

## Secret

`.env` tidak masuk Git. File itu dibundel ke dalam APK, jadi hanya boleh berisi nilai publik seperti anon key Supabase. Jangan pernah menaruh service role key di sana.
