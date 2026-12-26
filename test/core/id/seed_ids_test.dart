import 'package:flutter_test/flutter_test.dart';
import 'package:ikuyo_finance/core/id/entity_id.dart';
import 'package:ikuyo_finance/core/id/seed_ids.dart';
import 'package:ikuyo_finance/core/storage/database_seeder.dart';
import 'package:ikuyo_finance/features/asset/models/asset.dart';
import 'package:ikuyo_finance/features/category/models/category.dart';

import '../../support/objectbox_test_store.dart';
import '../../support/test_logger.dart';

// ! Salinan yang sengaja ditulis ulang: kalau test ini gagal, jangan sesuaikan
// ! angkanya. ID bawaan yang sudah dirilis tidak boleh berubah.
const _categories = {
  'Gaji': '4K6B290TFYN0TS25K1MA2DS1TK',
  'Bonus': '6CPYNKHXWR7192TQDTZH160J0T',
  'Investasi': '3MM14P8WWAB7497EJ1PP76D1C2',
  'Freelance': '46RM3F7Q20358WS82GS3XP6RD1',
  'Hadiah': '4N3GR9N7JRJF9Q955C9WQR2K5C',
  'Lainnya': '2DM88BTV00RV2DFZJXW75NJD3F',
  'Makanan': '25626Q8MFVGCTCTQNSPDTAVPTM',
  'Transportasi': '71Y57S48QXPE2C3DY9SK9Y0D5Y',
  'Belanja': '1JNYDAD43RE37BBYTMBRAVZ3PE',
  'Hiburan': '0Q1VFDEQ9Z6WX3TJVDHHEK551H',
  'Kesehatan': '4NXVN6SBA6M996ZG5HBS024HQ9',
  'Pendidikan': '0A3ST7YDZY5RZ4DA59P8X261C8',
  'Tagihan': '7X070FD6WYDRRGE4HKWVECB1EE',
  'Rumah Tangga': '0157MHY8RFB2R7YAJ63RYARDQX',
  'Pakaian': '5748JJ2HRERBV0XZ17QBC6GZ1D',
  'Olahraga': '5J51GX5K8E58YKHY7Q6C98E68K',
  'Kecantikan': '4TXBV0CNKNT1RDJR56Q9ZEV013',
  'Pengeluaran Lainnya': '1K0F7GE4Y2MF1M9Z3PQBZ2D735',
};

const _assets = {
  'Dompet': '31S0B00D0GT16R5XVD3XHC9R2Y',
  'SeaBank': '1B1PC2G8TNCB3DD7BMNY3T20GR',
  'NeoBank': '7YP54742ZPDZSS9PTCWW2ZE81K',
  'BNI': '5RF20QY7DXVVQ0PW8V91HHJXNP',
  'Mandiri': '3HYTX9VJK8WATZ25T3KA1YWP4K',
  'Jago': '5VG86EQS536H9NFYN3QK62T93D',
  'Dana': '57526YDZVCX4NJ2TE5J4TA7AW9',
  'Shopeepay': '42EZCHS5TXVE8J974YYAKE2AKJ',
  'GoPay': '7PJ373YFAMRARJX3VQ3JKA7PG4',
};

void main() {
  test('daftar ID bawaan terkunci', () {
    expect(seedCategoryIds, _categories);
    expect(seedAssetIds, _assets);
  });

  test('ID bawaan berasal dari rumus, sah, dan tidak ganda', () {
    for (final MapEntry(:key, :value) in seedCategoryIds.entries) {
      expect(value, hashEntityId('ikuyo-seed-v1:category:$key'), reason: key);
    }
    for (final MapEntry(:key, :value) in seedAssetIds.entries) {
      expect(value, hashEntityId('ikuyo-seed-v1:asset:$key'), reason: key);
    }
    final ids = [...seedCategoryIds.values, ...seedAssetIds.values];
    expect(ids.every(isEntityId), isTrue);
    expect(ids.toSet(), hasLength(27));
  });

  test('setiap data dari seeder punya ID tetap', () async {
    bootstrapTestLogger();
    final testStore = await ObjectBoxTestStore.open();
    addTearDown(testStore.close);

    await DatabaseSeeder(testStore.storage).seedAll();

    expect(
      testStore.storage.box<Category>().getAll().map((c) => c.name),
      unorderedEquals(seedCategoryIds.keys),
    );
    expect(
      testStore.storage.box<Asset>().getAll().map((a) => a.name),
      unorderedEquals(seedAssetIds.keys),
    );
  });
}
