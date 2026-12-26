import 'package:ikuyo_finance/core/locale/translator.dart';
import 'package:ikuyo_finance/core/locale/locale_keys.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:ikuyo_finance/core/extensions/logger_extension.dart';

class AutoBackupNotificationService {
  static const _channelId = 'auto_backup';
  static const _channelName = 'Auto Backup';
  static const _notifIdSuccess = 3001;
  static const _notifIdFailure = 3002;

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  Future<void> initialize() async {
    const android = AndroidInitializationSettings('ic_launcher_foreground');
    const ios = DarwinInitializationSettings();
    await _plugin.initialize(
      settings: const InitializationSettings(android: android, iOS: ios),
    );
    await _createChannel();
    logService('AutoBackupNotificationService diinisialisasi');
  }

  Future<void> initializeForBackground() async {
    const android = AndroidInitializationSettings('ic_launcher_foreground');
    const ios = DarwinInitializationSettings();
    await _plugin.initialize(
      settings: const InitializationSettings(android: android, iOS: ios),
    );
    await _createChannel();
  }

  Future<void> showSuccess(String filePath) async {
    final t = await loadTranslator();
    await _plugin.show(
      id: _notifIdSuccess,
      title: t(LocaleKeys.backupNotificationSuccessTitle),
      body: t(LocaleKeys.backupNotificationSuccessBody, {'path': filePath}),
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          _channelName,
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: false,
          presentSound: true,
        ),
      ),
    );
  }

  Future<void> showFailure(String errorMessage) async {
    final t = await loadTranslator();
    await _plugin.show(
      id: _notifIdFailure,
      title: t(LocaleKeys.backupNotificationFailureTitle),
      body: t(LocaleKeys.backupNotificationFailureBody, {
        'error': errorMessage,
      }),
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          _channelName,
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: false,
          presentSound: true,
        ),
      ),
    );
  }

  Future<void> _createChannel() async {
    const channel = AndroidNotificationChannel(
      _channelId,
      _channelName,
      importance: Importance.defaultImportance,
    );
    await _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(channel);
  }
}
