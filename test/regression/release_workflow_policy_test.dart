// Regression: REL-PREP / CI-LOCK. The release mechanics (secrets-free analyze
// and test, production .env validation, signing cleanup, APK verification,
// hashes, draft-only release) live in release-flutter.yaml of
// Rizz404/platform-workflows and are tested there. This app owns the values it
// passes: historical signer, package, minSdk, tested SDK, pinned ObjectBox
// library, synthetic test config, secrets and fail-closed Gradle signing.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'qa_workflow_policy_test.dart' show parseWorkflowYaml;

const _historicalCertSha256 =
    '3cb92848113a05569dc0647b1d1563d094b47ad167f0ee2ffdf382591c546feb';
const _appId = 'rizz.learn.finance.ikuyo_finance';
const _releaseVersion = '1.1.1+3';
// * build number of the published v1.1.0 (pubspec 1.1.0+2)
const _previousBuildNumber = 2;
const _testedFlutter = '3.44.5';

Map<String, Object?> _map(Object? o) => o! as Map<String, Object?>;

void main() {
  String read(String p) => File(p).readAsStringSync().replaceAll('\r\n', '\n');
  final workflow = _map(
    parseWorkflowYaml(read('.github/workflows/release.yaml')),
  );
  final job = _map(_map(workflow['jobs'])['release']);
  final inputs = _map(job['with']);
  final secrets = _map(job['secrets']);
  final qaEnv = _map(
    _map(parseWorkflowYaml(read('.github/workflows/qa.yml')))['env'],
  );
  final lock = read('pubspec.lock');

  test('REL-PREP the release is one call to the pinned platform workflow', () {
    expect(_map(workflow['jobs']).keys, ['release']);
    expect(job['steps'], isNull);
    expect(
      job['uses'],
      matches(
        RegExp(
          r'^Rizz404/platform-workflows/\.github/workflows/release-flutter\.yaml@([0-9a-f]{40}|__PLATFORM_SHA__)$',
        ),
      ),
    );
    expect(_map(workflow['permissions']), {'contents': 'read'});
    expect(_map(job['permissions']), {'contents': 'write'});
    expect(_map(_map(workflow['on'])['push'])['tags'], ['v*.*.*']);
  });

  test('REL-PREP the released identity is the historical one', () {
    expect(inputs['signer-cert-sha256'], _historicalCertSha256);
    expect(qaEnv['QA_EXPECTED_CERT_SHA256'], _historicalCertSha256);
    expect(inputs['package-name'], _appId);
    expect(inputs['app-name'], 'ikuyo-finance');
    expect(inputs['min-sdk'], '24');
    final gradle = read('android/app/build.gradle.kts');
    expect(gradle, contains('applicationId = "$_appId"'));
    expect(gradle, contains('minSdk = flutter.minSdkVersion'));
    expect(gradle, contains('versionCode = flutter.versionCode'));
    expect(gradle, contains('versionName = flutter.versionName'));
  });

  test('REL-PREP a required release signature cannot fall back to debug', () {
    final gradle = read('android/app/build.gradle.kts');
    // * the platform release workflow sets this one, qa.yml the prefixed one
    expect(
      gradle,
      contains('System.getenv("REQUIRE_RELEASE_SIGNING") == "true"'),
    );
    expect(
      gradle,
      contains('System.getenv("IKUYO_REQUIRE_RELEASE_SIGNING") == "true"'),
    );
    expect(gradle, contains('Release signing required but'));
  });

  test('CI-LOCK the tested SDK and ObjectBox library match qa.yml', () {
    expect(inputs['flutter-version'], _testedFlutter);
    expect(qaEnv['FLUTTER_VERSION'], _testedFlutter);
    final lower = RegExp(
      r'\n  flutter: ">=(\d+)\.(\d+)\.(\d+)"',
    ).firstMatch(lock)!;
    final pin = _testedFlutter.split('.').map(int.parse).toList();
    var cmp = 0;
    for (var i = 0; i < 3 && cmp == 0; i++) {
      cmp = pin[i].compareTo(int.parse(lower.group(i + 1)!));
    }
    expect(cmp, greaterThanOrEqualTo(0));
    expect(
      inputs['test-library-url'],
      'https://github.com/objectbox/objectbox-c/releases/download/v${qaEnv['OBX_C_VERSION']}/objectbox-linux-x64.tar.gz',
    );
    expect(inputs['test-library-sha256'], qaEnv['OBX_C_SHA256']);
    expect(inputs['test-library-path'], 'lib/libobjectbox.so');
    expect(inputs.containsKey('fatal-infos'), isFalse);
  });

  test('REL-PREP tests get a synthetic config, never real secrets', () {
    expect(
      '${inputs['test-env']}'.trim(),
      'SUPABASE_URL=http://127.0.0.1:9\nSUPABASE_ANON_KEY=synthetic-qa-key-not-a-secret',
    );
    expect(inputs.toString(), isNot(contains('secrets.')));
    expect(inputs['env-keys'], 'SUPABASE_URL SUPABASE_ANON_KEY');
  });

  test('REL-PREP only the signing and backend secrets are passed', () {
    expect(secrets.keys, [
      'KEYSTORE_BASE64',
      'KEYSTORE_PASSWORD',
      'KEY_PASSWORD',
      'KEY_ALIAS',
      'DOTENV',
    ]);
    for (final k in secrets.keys.take(4)) {
      expect(secrets[k], '\${{ secrets.$k }}');
    }
    expect(
      '${secrets['DOTENV']}'.trim(),
      'SUPABASE_URL=\${{ secrets.SUPABASE_URL }}\nSUPABASE_ANON_KEY=\${{ secrets.SUPABASE_ANON_KEY }}',
    );
  });

  test('REL-PREP pubspec carries the next patch release version', () {
    final version = RegExp(
      r'^version:\s*(\S+)\s*$',
      multiLine: true,
    ).firstMatch(read('pubspec.yaml'))!.group(1)!;
    expect(version, _releaseVersion);
    expect(
      int.parse(version.split('+').last),
      greaterThan(_previousBuildNumber),
    );
  });
}
