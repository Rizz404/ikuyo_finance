import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ikuyo_finance/core/locale/cubit/locale_cubit.dart';
import 'package:ikuyo_finance/core/locale/locale_keys.dart';
import 'package:ikuyo_finance/core/locale/translator.dart';
import 'package:ikuyo_finance/core/storage/storage_keys.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/test_logger.dart';

Set<String> _keys(Object? node, [String prefix = '']) => node is Map
    ? {
        for (final entry in node.entries)
          ..._keys(entry.value, '$prefix${entry.key}.'),
      }
    : {prefix.substring(0, prefix.length - 1)};

Set<String> _bundle(String tag) =>
    _keys(jsonDecode(File('assets/translations/$tag.json').readAsStringSync()));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(bootstrapTestLogger);

  test('kedua bahasa punya kunci yang sama, dan tiap LocaleKeys ada', () {
    final en = _bundle('en-US');
    expect(_bundle('id-ID'), en);

    final used = RegExp(r"= '([\w.]+)';")
        .allMatches(File('lib/core/locale/locale_keys.dart').readAsStringSync())
        .map((m) => m[1]!);
    // * Sebagian kunci hanya awalan, mis. dataCheck.issue.<jenis>
    expect(
      used.where((k) => !en.any((e) => e == k || e.startsWith('$k.'))),
      isEmpty,
    );
  });

  // * EasyLocalization menimpa kunci yang sama dengan "id_ID"
  for (final stored in ['indonesian', 'id_ID']) {
    test('bahasa tersimpan "$stored" tetap Indonesia', () async {
      SharedPreferences.setMockInitialValues({StorageKeys.locale: stored});
      final cubit = LocaleCubit(await SharedPreferences.getInstance());
      addTearDown(cubit.close);
      expect(cubit.state.currentLocale, SupportedLocale.indonesian);

      final t = await loadTranslator();
      expect(
        t(LocaleKeys.autoNotificationSuccessBody, {
          'name': 'Gaji',
          'count': '2',
        }),
        'Gaji: 2 transaksi berhasil dibuat',
      );
    });
  }

  for (final (device, expected) in [
    ('en', 'Auto Backup Failed'),
    ('id', 'Auto Backup Gagal'),
  ]) {
    testWidgets('tanpa pilihan bahasa, notifikasi ikut perangkat: $device', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      tester.platformDispatcher.localeTestValue = Locale(device);
      addTearDown(tester.platformDispatcher.clearLocaleTestValue);
      final title = await tester.runAsync(
        () async =>
            (await loadTranslator())(LocaleKeys.backupNotificationFailureTitle),
      );
      expect(title, expected);
    });
  }
}
