import 'dart:io';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:ikuyo_finance/core/extensions/logger_extension.dart';
import 'package:ikuyo_finance/core/locale/locale_keys.dart';
import 'package:share_plus/share_plus.dart';

/// Diganti di test
Future<void> Function(File file) shareFile = (file) =>
    SharePlus.instance.share(ShareParams(files: [XFile(file.path)]));

/// Membagikan salinan database setelah memperingatkan bahwa isinya terbuka
Future<void> shareDatabaseCopy(BuildContext context, File file) async {
  final agreed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(LocaleKeys.dataMigrationUnencryptedTitle.tr()),
      content: Text(LocaleKeys.dataMigrationUnencryptedWarning.tr()),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(LocaleKeys.dataMigrationCancel.tr()),
        ),
        FilledButton(
          key: const Key('share_copy_confirm'),
          onPressed: () => Navigator.pop(context, true),
          child: Text(LocaleKeys.dataMigrationShare.tr()),
        ),
      ],
    ),
  );
  if (agreed != true) return;
  try {
    await shareFile(file);
  } catch (e) {
    talker.warning('Salinan gagal dibagikan: ${e.runtimeType}');
    if (!context.mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(content: Text(LocaleKeys.dataMigrationShareFailed.tr())),
    );
  }
}
