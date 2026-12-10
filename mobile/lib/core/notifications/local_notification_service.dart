import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Servicio de notificaciones locales nativas para avisos de actividades en el campus.
///
/// Compatible con Android 13+ (`POST_NOTIFICATIONS`), iOS y escritorio Linux.
class LocalNotificationService {
  LocalNotificationService._();

  static final LocalNotificationService instance = LocalNotificationService._();

  static const String _channelId = 'campus_upiit_events';
  static const String _channelName = 'Actividades del campus';
  static const String _channelDescription =
      'Avisos sobre conferencias, talleres y eventos próximos en la UPIIT.';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  void Function(String? payload)? _onTapCallback;

  Future<void> initialize({
    void Function(String? payload)? onNotificationTap,
  }) async {
    _onTapCallback = onNotificationTap;
    if (_initialized) return;

    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );
    const darwinSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    const linuxSettings = LinuxInitializationSettings(
      defaultActionName: 'Abrir actividad',
    );

    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: darwinSettings,
      macOS: darwinSettings,
      linux: linuxSettings,
    );

    try {
      await _plugin.initialize(
        settings: initSettings,
        onDidReceiveNotificationResponse: (NotificationResponse response) {
          _onTapCallback?.call(response.payload);
        },
      );
      _initialized = true;
    } catch (_) {
      // En entornos de pruebas sin canal nativo disponible se ignora de forma segura.
    }
  }

  /// Solicita permiso de notificaciones en Android 13+ o iOS cuando el usuario
  /// inicia sesión o activa los avisos.
  Future<bool> requestPermissionsIfNeeded() async {
    if (kIsWeb || !_initialized) return false;

    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        final androidPlugin = _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();
        final granted = await androidPlugin?.requestNotificationsPermission();
        return granted ?? true;
      }

      if (defaultTargetPlatform == TargetPlatform.iOS) {
        final iosPlugin = _plugin
            .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin
            >();
        final granted = await iosPlugin?.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        );
        return granted ?? false;
      }
    } catch (_) {
      return false;
    }

    return true;
  }

  /// Muestra una notificación del sistema al publicarse una actividad nueva.
  Future<void> showEventNotification({
    required String eventId,
    required String title,
    required String body,
  }) async {
    if (!_initialized) return;

    const androidDetails = AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: _channelDescription,
      importance: Importance.high,
      priority: Priority.high,
    );

    const darwinDetails = DarwinNotificationDetails();
    const linuxDetails = LinuxNotificationDetails();

    const details = NotificationDetails(
      android: androidDetails,
      iOS: darwinDetails,
      macOS: darwinDetails,
      linux: linuxDetails,
    );

    try {
      await _plugin.show(
        id: eventId.hashCode & 0x7fffffff,
        title: title,
        body: body,
        notificationDetails: details,
        payload: eventId,
      );
    } catch (_) {
      // Evita interrumpir el flujo principal si el sistema operativo bloquea avisos.
    }
  }
}
