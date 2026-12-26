import 'dart:convert';
import 'dart:io';

/// Data uji buatan dari tiap versi aplikasi (lihat
/// `test/fixtures/migration/README.md`). Set besar tidak masuk repo; set
/// variabel lingkungan `IKUYO_MIGRATION_DATA` untuk ikut mengujinya.
class MigrationFixture {
  final String name;
  final Directory directory;

  const MigrationFixture(this.name, this.directory);

  Map<String, dynamic> get expected => _json('expected.json');
  Map<String, dynamic> get backup => _json('backup.json');

  /// Salinan sementara; database asli tidak pernah dibuka langsung
  Directory copyDatabase() {
    final copy = Directory.systemTemp.createTempSync('ikuyo_fixture_');
    File('${directory.path}/db/data.mdb').copySync('${copy.path}/data.mdb');
    return copy;
  }

  Map<String, dynamic> _json(String file) =>
      jsonDecode(File('${directory.path}/$file').readAsStringSync())
          as Map<String, dynamic>;
}

List<MigrationFixture> migrationFixtures() {
  final external = Platform.environment['IKUYO_MIGRATION_DATA'];
  return [
    for (final version in ['v1.0.0', 'v1.1.0', 'v1.1.1'])
      for (final scenario in ['normal-idr', 'normal-usd', 'edge-idr'])
        MigrationFixture(
          '$version/$scenario',
          Directory('test/fixtures/migration/$version/$scenario'),
        ),
    if (external != null &&
        Directory('$external/v1.1.1/large-idr').existsSync())
      MigrationFixture(
        'v1.1.1/large-idr',
        Directory('$external/v1.1.1/large-idr'),
      ),
  ];
}
