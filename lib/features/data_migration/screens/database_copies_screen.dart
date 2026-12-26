import 'dart:io';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:ikuyo_finance/core/locale/locale_keys.dart';
import 'package:ikuyo_finance/features/data_migration/services/database_copy.dart';
import 'package:ikuyo_finance/features/data_migration/services/database_restore.dart';
import 'package:ikuyo_finance/features/data_migration/widgets/confirm_restore.dart';
import 'package:ikuyo_finance/features/data_migration/widgets/share_copy.dart';
import 'package:ikuyo_finance/shared/widgets/screen_wrapper.dart';

/// Salinan database sebelum migrasi: hanya pengguna yang menghapusnya
class DatabaseCopiesScreen extends StatefulWidget {
  final Future<Directory> Function() directory;

  /// Null berarti pemulihan tidak tersedia
  final RestoreCopy? onRestore;

  const DatabaseCopiesScreen({
    super.key,
    this.directory = databaseCopiesDirectory,
    this.onRestore,
  });

  @override
  State<DatabaseCopiesScreen> createState() => _DatabaseCopiesScreenState();
}

class _DatabaseCopiesScreenState extends State<DatabaseCopiesScreen> {
  List<File>? _copies;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final directory = await widget.directory();
    if (mounted) setState(() => _copies = listDatabaseCopies(directory));
  }

  Future<void> _delete(File file) async {
    final agreed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(LocaleKeys.dataMigrationDeleteCopy.tr()),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(LocaleKeys.dataMigrationCancel.tr()),
          ),
          FilledButton(
            key: const Key('delete_copy_confirm'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(LocaleKeys.dataMigrationDelete.tr()),
          ),
        ],
      ),
    );
    if (agreed != true) return;
    if (file.existsSync()) file.deleteSync();
    await _load();
  }

  Future<void> _restore(File file) async {
    if (await confirmRestore(context)) await widget.onRestore!(file);
  }

  String _kind(File file) =>
      (file.uri.pathSegments.last.startsWith(restoreCopyPrefix)
              ? LocaleKeys.dataMigrationCopyBeforeRestore
              : LocaleKeys.dataMigrationCopyBeforeUpdate)
          .tr();

  @override
  Widget build(BuildContext context) {
    final copies = _copies;
    return Scaffold(
      appBar: AppBar(
        title: Text(LocaleKeys.dataMigrationCopiesTitle.tr()),
        centerTitle: true,
      ),
      body: ScreenWrapper(
        child: copies == null
            ? const Center(child: CircularProgressIndicator())
            : copies.isEmpty
            ? Center(child: Text(LocaleKeys.dataMigrationCopiesEmpty.tr()))
            : ListView(
                children: [
                  for (final file in copies)
                    ListTile(
                      title: Text(
                        DateFormat.yMMMd(
                          context.locale.toString(),
                        ).add_Hm().format(file.lastModifiedSync()),
                      ),
                      subtitle: Text(
                        '${_kind(file)} · '
                        '${(file.lengthSync() / 1024).ceil()}\u00A0KB',
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (widget.onRestore != null)
                            IconButton(
                              icon: const Icon(Icons.restore),
                              tooltip: LocaleKeys.dataMigrationRestore.tr(),
                              onPressed: () => _restore(file),
                            ),
                          IconButton(
                            icon: const Icon(Icons.share_outlined),
                            tooltip: LocaleKeys.dataMigrationShare.tr(),
                            onPressed: () => shareDatabaseCopy(context, file),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete_outline),
                            tooltip: LocaleKeys.dataMigrationDelete.tr(),
                            onPressed: () => _delete(file),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}
