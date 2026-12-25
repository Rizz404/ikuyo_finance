import 'dart:io';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:ikuyo_finance/core/locale/locale_keys.dart';
import 'package:ikuyo_finance/features/data_migration/services/database_copy.dart';
import 'package:ikuyo_finance/features/data_migration/widgets/share_copy.dart';
import 'package:ikuyo_finance/shared/widgets/screen_wrapper.dart';

/// Salinan database sebelum migrasi: hanya pengguna yang menghapusnya
class DatabaseCopiesScreen extends StatefulWidget {
  final Future<Directory> Function() directory;

  const DatabaseCopiesScreen({
    super.key,
    this.directory = databaseCopiesDirectory,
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
                      subtitle: Text('${(file.lengthSync() / 1024).ceil()} KB'),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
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
