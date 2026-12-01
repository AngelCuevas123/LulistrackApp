import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Retroalimentación háptica con vibración nativa en Android y fallback Flutter.
class HapticService {
  HapticService._();

  static const String preferenceKey = 'immersive_haptics_enabled';
  static const MethodChannel _channel = MethodChannel('com.lulistrack/haptics');
  static final Map<String, DateTime> _lastFeedback = <String, DateTime>{};

  static Future<bool> get isEnabled async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(preferenceKey) ?? true;
  }

  static Future<bool> _canPlay(String event, {int cooldownMs = 450}) async {
    if (!await isEnabled) return false;
    final now = DateTime.now();
    final previous = _lastFeedback[event];
    if (previous != null &&
        now.difference(previous).inMilliseconds < cooldownMs) {
      return false;
    }
    _lastFeedback[event] = now;
    return true;
  }

  /// Patrón nativo: cada duración representa una pausa/vibración alternada.
  static Future<void> _play(
    List<int> timings, {
    int amplitude = 180,
  }) async {
    try {
      await _channel.invokeMethod<void>('vibrate', <String, dynamic>{
        'timings': timings,
        'amplitude': amplitude.clamp(1, 255),
      });
    } on PlatformException catch (error) {
      // El fallback mantiene respuesta en dispositivos sin canal nativo.
      debugPrint('Vibración nativa no disponible: ${error.message}');
      await HapticFeedback.vibrate();
    } on MissingPluginException {
      await HapticFeedback.vibrate();
    }
  }

  static Future<void> test() async {
    if (await _canPlay('haptic_test', cooldownMs: 800)) {
      await _play(<int>[0, 90, 70, 160], amplitude: 220);
    }
  }

  static Future<void> newOrder() async {
    if (await _canPlay('order_alert', cooldownMs: 1800)) {
      await _play(<int>[0, 75], amplitude: 130);
    }
  }

  static Future<void> notificationReceived() async {
    if (await _canPlay('notification', cooldownMs: 1800)) {
      await _play(<int>[0, 75, 70, 75], amplitude: 150);
    }
  }

  static Future<void> orderAccepted() async {
    if (await _canPlay('order_accepted')) {
      await _play(<int>[0, 110], amplitude: 190);
    }
  }

  static Future<void> deliveryCompleted() async {
    if (await _canPlay('delivery_completed')) {
      await _play(<int>[0, 90, 65, 90, 65, 180], amplitude: 230);
    }
  }

  static Future<void> deliveryPending() async {
    if (await _canPlay('delivery_pending')) {
      await _play(<int>[0, 100, 130, 100], amplitude: 175);
    }
  }

  static Future<void> incidentReported() async {
    if (await _canPlay('incident_reported', cooldownMs: 1200)) {
      await _play(<int>[0, 170, 100, 170], amplitude: 230);
    }
  }

  static Future<void> failure() async {
    if (await _canPlay('failure')) {
      await _play(<int>[0, 260, 120, 260], amplitude: 255);
    }
  }

  static Future<void> syncRecovered() async {
    if (await _canPlay('sync_recovered')) {
      await _play(<int>[0, 90, 70, 70], amplitude: 180);
    }
  }

  static Future<void> light() => newOrder();
  static Future<void> success() => orderAccepted();
  static Future<void> warning() => deliveryPending();
  static Future<void> error() => failure();
}
