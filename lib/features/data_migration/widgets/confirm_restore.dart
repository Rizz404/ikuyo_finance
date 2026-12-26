import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:ikuyo_finance/core/locale/locale_keys.dart';

Future<bool> confirmRestore(BuildContext context) async {
  final agreed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(LocaleKeys.dataMigrationRestoreTitle.tr()),
      content: Text(LocaleKeys.dataMigrationRestoreWarning.tr()),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(LocaleKeys.dataMigrationCancel.tr()),
        ),
        FilledButton(
          key: const Key('restore_confirm'),
          onPressed: () => Navigator.pop(context, true),
          child: Text(LocaleKeys.dataMigrationRestore.tr()),
        ),
      ],
    ),
  );
  return agreed ?? false;
}
