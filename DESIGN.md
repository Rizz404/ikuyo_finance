# Desain

Sumber kebenaran: `lib/core/theme/app_colors.dart`, `lib/core/theme/app_theme.dart`, dan `lib/shared/widgets/`.

## Prinsip

Material 3 dengan palet terinspirasi Kita Ikuyo: dasar netral, merah sebagai warna identitas, kuning sebagai aksen aksi.

## Warna

| Token | Terang | Gelap |
|---|---|---|
| `background` | `#FFFBFA` | `#121212` |
| `surface` | `#FFFFFF` | `#1E1E1E` |
| `primary` | `#E53935` | `#EF5350` |
| `accent` | `#FFD600` | `#FFD600` |
| `textPrimary` | `#212121` | `#EEEEEE` |
| `textSecondary` | `#666666` | `#B0B0B0` |
| `border` | `#E0E0E0` | `#424242` |

Warna semantik: `success` `#43A047`, `warning` `#FFA000`, `error` `#D32F2F`, `info` `#1976D2`. `error` sengaja dibedakan dari `primary`.

## Tipografi

- Poppins untuk display, headline, dan title.
- Inter untuk body dan label.

Keduanya dibundel di `assets/fonts/`.

## Bentuk

Radius 8 untuk tombol dan input, 12 untuk kartu, 16 untuk dialog dan FAB, 20 untuk sisi atas bottom sheet. Elevation umumnya 0, dengan border sebagai pemisah.

## Komponen

Pakai widget di `lib/shared/widgets/` sebelum membuat baru, misalnya `AppButton`, `AppTextField`, `AppDropdown`, `AppSearchableDropdown`, `AppDateTimePicker`, `AppText`, dan `ScreenWrapper`.

## Aksesibilitas

- Layar harus tetap utuh pada lebar 320 px dengan teks diperbesar (`848cb56`).
- Kontras teks sekunder diperiksa di `test/regression/readable_amounts_test.dart`.

## Celah yang diketahui

- Tema gelap hanya mengatur `ColorScheme`, `TextTheme`, dan `AppBarTheme`. Theme komponen lain belum disalin dari tema terang.
- `TextTheme` tema gelap tidak menetapkan Poppins dan Inter.
- Kontras placeholder dan nominal hijau di tema terang masih di bawah 4,5:1 (dari catatan lama).
