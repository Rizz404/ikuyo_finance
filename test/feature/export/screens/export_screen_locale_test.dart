// Layar ekspor meneruskan bahasa aktif ke file: label dan nama bulan.
import 'dart:io';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ikuyo_finance/core/locale/locale_keys.dart';
import 'package:ikuyo_finance/features/asset/models/asset.dart';
import 'package:ikuyo_finance/features/export/bloc/export_bloc.dart';
import 'package:ikuyo_finance/shared/widgets/app_button.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../support/test_app.dart';
import '../../../support/xlsx_cells.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'ekspor dari layar berbahasa Indonesia',
    (tester) async {
      final dir = Directory.systemTemp.createTempSync('ikuyo_export_locale_');
      addTearDown(() => dir.deleteSync(recursive: true));
      SharedPreferences.setMockInitialValues({
        'export_excel_directory': dir.path,
      });
      rootBundle.clear();
      tester.view.physicalSize = const Size(1200, 6000);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      final app = await TestApp.boot();
      addTearDown(app.close);
      app.storage.box<Asset>().put(
        Asset(name: 'Kas', type: 0)..openingBalanceMinor = 1000,
      );

      await tester.pumpWidget(app.build());
      await tester.pumpAndSettle();
      final context = tester.element(find.byType(Navigator).first);
      await context.setLocale(const Locale('id', 'ID'));
      app.router.push('/export');
      await tester.pumpAndSettle();

      final bloc = tester
          .element(find.byType(Navigator).first)
          .read<ExportBloc>();
      await tester.tap(
        find.widgetWithText(
          AppButton,
          LocaleKeys.exportScreenExportButton.tr(),
        ),
      );
      for (
        var i = 0;
        i < 100 && bloc.state.status != ExportStatus.success;
        i++
      ) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();
      }
      expect(
        bloc.state.status,
        ExportStatus.success,
        reason: bloc.state.message,
      );

      final sheet = readRawXlsx(bloc.state.savedPath!)['Aset']!;
      expect(sheet['D1'].value, 'Saldo');
      expect(sheet['D2'].toString(), 'n|1000|#,##0');
      expect(sheet['E2'].format, r'[$-421]dd mmm yyyy hh:mm');

      // * Toast menutup sendiri setelah 4 detik
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
    },
    timeout: const Timeout(Duration(seconds: 60)),
  );
}
