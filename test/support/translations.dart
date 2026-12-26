import 'dart:convert';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// * Pemuat terjemahan untuk widget test. `rootBundle.loadString` memindahkan
/// decode file di atas 50 KB ke isolate lain, yang tidak pernah selesai di
/// dalam fake async
class TestTranslations extends AssetLoader {
  const TestTranslations();

  @override
  Future<Map<String, dynamic>> load(String path, Locale locale) async {
    final data = await rootBundle.load('$path/${locale.toLanguageTag()}.json');
    return jsonDecode(utf8.decode(Uint8List.sublistView(data)))
        as Map<String, dynamic>;
  }
}
