import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:ikuyo_finance/core/locale/cubit/locale_cubit.dart';
import 'package:ikuyo_finance/core/storage/storage_keys.dart';
import 'package:shared_preferences/shared_preferences.dart';

typedef Translator = String Function(String key, [Map<String, String> args]);

/// * Terjemahan tanpa `EasyLocalization`, untuk notifikasi dari isolate latar
Future<Translator> loadTranslator() async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.reload();
  final stored = prefs.getString(StorageKeys.locale);
  // * Belum pernah dipilih: tampilan mengikuti bahasa perangkat
  final locale = stored == null
      ? SupportedLocale.fromLocale(
          WidgetsBinding.instance.platformDispatcher.locale,
        ).locale
      : SupportedLocale.fromCode(stored).locale;
  final Object? json = jsonDecode(
    await rootBundle.loadString(
      'assets/translations/${locale.toLanguageTag()}.json',
    ),
  );

  return (String key, [Map<String, String> args = const {}]) {
    var node = json;
    for (final part in key.split('.')) {
      node = node is Map ? node[part] : null;
    }
    var text = node is String ? node : key;
    args.forEach((name, value) => text = text.replaceAll('{$name}', value));
    return text;
  };
}
