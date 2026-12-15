import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class NotificationService {
  static const String loginMessage =
      'Inicio de sesión exitoso. Bienvenido a la aplicación';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _ready = false;

  Future<void> init() async {
    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    );
    await _plugin.initialize(settings: settings);

    await _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.requestNotificationsPermission();
    _ready = true;
  }

  Future<void> showLoginSuccess() async {
    if (!_ready) return;
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'login_channel',
        'Inicio de sesión',
        channelDescription: 'Avisos de acceso a la aplicación',
        importance: Importance.high,
        priority: Priority.high,
      ),
    );
    try {
      await _plugin.show(
        id: 1,
        title: 'Acceso seguro',
        body: loginMessage,
        notificationDetails: details,
      );
    } catch (_) {}
  }
}
