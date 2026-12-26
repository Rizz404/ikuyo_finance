import 'package:flutter_test/flutter_test.dart';
import 'package:ikuyo_finance/core/id/entity_id.dart';

void main() {
  group('ID huruf besar', () {
    test('ID lama berhuruf kecil menjadi ID yang diterima server', () {
      const old = '01mannnegtj1v6ckmcky9e4v6e';

      expect(isEntityId(old), isFalse);
      expect(toEntityId(old), '01MANNNEGTJ1V6CKMCKY9E4V6E');
      expect(isEntityId(toEntityId(old)), isTrue);
    });

    test('menolak panjang dan huruf di luar Crockford base32', () {
      expect(isEntityId('01KD8V4T9M3C6X2R7YQZ5W1AB'), isFalse);
      expect(isEntityId('01KD8V4T9M3C6X2R7YQZ5W1ABEE'), isFalse);
      for (final letter in ['I', 'L', 'O', 'U', '-']) {
        expect(isEntityId('01KD8V4T9M3C6X2R7YQZ5W1AB$letter'), isFalse);
      }
    });

    test('melaporkan ID yang menjadi sama', () {
      expect(entityIdCollisions(['abc', 'def', 'ABC', 'aBc']), {
        'ABC': ['abc', 'ABC', 'aBc'],
      });
      expect(entityIdCollisions(['abc', 'def']), isEmpty);
      expect(entityIdCollisions([]), isEmpty);
    });
  });

  group('ID transaksi otomatis', () {
    // * Disalin dari tabel contoh di api-sync.md repo ikuyo-finance-cloud
    const examples = [
      (
        '01KD8V4T9M3C6X2R7YQZ5W1ABE',
        '2026-12-24T08:00',
        '5VM98JDD6MA1J2V5YHM9VS10K7',
      ),
      (
        '01KD8V4T9M3C6X2R7YQZ5W1ABE',
        '2026-12-25T08:00',
        '5EZT2M8XFHDE6B96NAMTDGJ9HV',
      ),
      (
        '01KD8V1N5S7H2J4K6M8P0Q3RTV',
        '2026-12-24T08:00',
        '40XYBW534G9PMXA449XQ60GPHE',
      ),
      (
        '00000000000000000000000000',
        '2028-02-29T23:59',
        '4PD8FY9C6Q0SD8X3PG9ZR3CRDZ',
      ),
    ];

    test('cocok dengan semua contoh server', () {
      for (final (itemId, scheduledFor, expected) in examples) {
        expect(recurringTransactionId(itemId, scheduledFor), expected);
      }
    });

    test('ID item berhuruf kecil memberi hasil yang sama', () {
      final (itemId, scheduledFor, expected) = examples.first;

      expect(
        recurringTransactionId(itemId.toLowerCase(), scheduledFor),
        expected,
      );
    });
  });
}
