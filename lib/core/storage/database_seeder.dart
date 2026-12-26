import 'package:ikuyo_finance/core/currency/utils/currency_book.dart';
import 'package:ikuyo_finance/core/id/seed_ids.dart';
import 'package:ikuyo_finance/core/storage/objectbox_storage.dart';
import 'package:ikuyo_finance/core/extensions/logger_extension.dart';
import 'package:ikuyo_finance/features/category/models/category.dart';
import 'package:ikuyo_finance/features/asset/models/asset.dart';

/// Seeder untuk data awal aplikasi
/// Hanya dijalankan sekali saat pertama kali install
class DatabaseSeeder {
  final ObjectBoxStorage _storage;

  DatabaseSeeder(this._storage);

  /// Seed semua data default
  Future<void> seedAll() async {
    await _seedCategories();
    await _seedAssets();
  }

  /// Seed kategori default
  Future<void> _seedCategories() async {
    final box = _storage.box<Category>();

    // * Skip jika sudah ada data
    if (box.count() > 0) {
      logInfo('Categories already seeded, skipping...');
      return;
    }

    logInfo('Seeding default categories...');

    final categories = [
      // * Income categories
      Category(
        ulid: seedCategoryIds['Gaji'],
        name: 'Gaji',
        type: CategoryType.income.index,
        icon: 'work_outline',
        color: '#4CAF50',
      ),
      Category(
        ulid: seedCategoryIds['Bonus'],
        name: 'Bonus',
        type: CategoryType.income.index,
        icon: 'card_giftcard',
        color: '#8BC34A',
      ),
      Category(
        ulid: seedCategoryIds['Investasi'],
        name: 'Investasi',
        type: CategoryType.income.index,
        icon: 'trending_up',
        color: '#009688',
      ),
      Category(
        ulid: seedCategoryIds['Freelance'],
        name: 'Freelance',
        type: CategoryType.income.index,
        icon: 'laptop_mac',
        color: '#00BCD4',
      ),
      Category(
        ulid: seedCategoryIds['Hadiah'],
        name: 'Hadiah',
        type: CategoryType.income.index,
        icon: 'redeem',
        color: '#E91E63',
      ),
      Category(
        ulid: seedCategoryIds['Lainnya'],
        name: 'Lainnya',
        type: CategoryType.income.index,
        icon: 'more_horiz',
        color: '#9E9E9E',
      ),

      // * Expense categories
      Category(
        ulid: seedCategoryIds['Makanan'],
        name: 'Makanan',
        type: CategoryType.expense.index,
        icon: 'restaurant',
        color: '#FF5722',
      ),
      Category(
        ulid: seedCategoryIds['Transportasi'],
        name: 'Transportasi',
        type: CategoryType.expense.index,
        icon: 'directions_car',
        color: '#795548',
      ),
      Category(
        ulid: seedCategoryIds['Belanja'],
        name: 'Belanja',
        type: CategoryType.expense.index,
        icon: 'shopping_bag',
        color: '#F44336',
      ),
      Category(
        ulid: seedCategoryIds['Hiburan'],
        name: 'Hiburan',
        type: CategoryType.expense.index,
        icon: 'movie',
        color: '#9C27B0',
      ),
      Category(
        ulid: seedCategoryIds['Kesehatan'],
        name: 'Kesehatan',
        type: CategoryType.expense.index,
        icon: 'local_hospital',
        color: '#E91E63',
      ),
      Category(
        ulid: seedCategoryIds['Pendidikan'],
        name: 'Pendidikan',
        type: CategoryType.expense.index,
        icon: 'school',
        color: '#3F51B5',
      ),
      Category(
        ulid: seedCategoryIds['Tagihan'],
        name: 'Tagihan',
        type: CategoryType.expense.index,
        icon: 'receipt_long',
        color: '#607D8B',
      ),
      Category(
        ulid: seedCategoryIds['Rumah Tangga'],
        name: 'Rumah Tangga',
        type: CategoryType.expense.index,
        icon: 'home',
        color: '#FF9800',
      ),
      Category(
        ulid: seedCategoryIds['Pakaian'],
        name: 'Pakaian',
        type: CategoryType.expense.index,
        icon: 'checkroom',
        color: '#673AB7',
      ),
      Category(
        ulid: seedCategoryIds['Olahraga'],
        name: 'Olahraga',
        type: CategoryType.expense.index,
        icon: 'fitness_center',
        color: '#4CAF50',
      ),
      Category(
        ulid: seedCategoryIds['Kecantikan'],
        name: 'Kecantikan',
        type: CategoryType.expense.index,
        icon: 'face_retouching_natural',
        color: '#E91E63',
      ),
      Category(
        ulid: seedCategoryIds['Pengeluaran Lainnya'],
        name: 'Pengeluaran Lainnya',
        type: CategoryType.expense.index,
        icon: 'more_horiz',
        color: '#9E9E9E',
      ),
    ];

    box.putMany(categories);
    logInfo('Seeded ${categories.length} categories');
  }

  /// Seed asset default
  Future<void> _seedAssets() async {
    final box = _storage.box<Asset>();

    // * Skip jika sudah ada data
    if (box.count() > 0) {
      logInfo('Assets already seeded, skipping...');
      return;
    }

    logInfo('Seeding default assets...');

    final assets = [
      Asset(
        ulid: seedAssetIds['Dompet'],
        name: 'Dompet',
        type: AssetType.cash.index,
        icon: 'wallet',
      ),
      Asset(
        ulid: seedAssetIds['SeaBank'],
        name: 'SeaBank',
        type: AssetType.bank.index,
        icon: 'account_balance',
      ),
      Asset(
        ulid: seedAssetIds['NeoBank'],
        name: 'NeoBank',
        type: AssetType.bank.index,
        icon: 'account_balance',
      ),
      Asset(
        ulid: seedAssetIds['BNI'],
        name: 'BNI',
        type: AssetType.bank.index,
        icon: 'account_balance',
      ),
      Asset(
        ulid: seedAssetIds['Mandiri'],
        name: 'Mandiri',
        type: AssetType.bank.index,
        icon: 'account_balance',
      ),
      Asset(
        ulid: seedAssetIds['Jago'],
        name: 'Jago',
        type: AssetType.bank.index,
        icon: 'account_balance',
      ),
      Asset(
        ulid: seedAssetIds['Dana'],
        name: 'Dana',
        type: AssetType.eWallet.index,
        icon: 'account_balance_wallet',
      ),
      Asset(
        ulid: seedAssetIds['Shopeepay'],
        name: 'Shopeepay',
        type: AssetType.eWallet.index,
        icon: 'account_balance_wallet',
      ),
      Asset(
        ulid: seedAssetIds['GoPay'],
        name: 'GoPay',
        type: AssetType.eWallet.index,
        icon: 'account_balance_wallet',
      ),
    ];

    final currency = CurrencyBook.read(_storage.store).main.name;
    for (final asset in assets) {
      asset.openingBalanceMinor = 0;
      asset.currency = currency;
    }
    box.putMany(assets);
    logInfo('Seeded ${assets.length} assets');
  }
}
