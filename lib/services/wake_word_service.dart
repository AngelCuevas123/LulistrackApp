import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Local Android wake-word detection through the openWakeWord Android runtime.
/// The custom Spanish ONNX classifier is supplied separately in Android assets.
class WakeWordService {
  WakeWordService._() {
    _channel.setMethodCallHandler(_handleNativeCall);
  }

  static final WakeWordService instance = WakeWordService._();

  static const MethodChannel _channel =
      MethodChannel('com.lulistrack/wake_word');

  VoidCallback? _onWakeWord;
  bool _running = false;
  bool _starting = false;

  bool get isRunning => _running;

  void configure({required VoidCallback onWakeWord}) {
    _onWakeWord = onWakeWord;
  }

  Future<void> _handleNativeCall(MethodCall call) async {
    if (call.method == 'detected') {
      _running = false;
      _onWakeWord?.call();
    }
  }

  Future<bool> start() async {
    if (!Platform.isAndroid) {
      debugPrint('Oye, Luli: la detección openWakeWord está configurada para Android.');
      return false;
    }
    if (_running) return true;
    if (_starting) return false;

    _starting = true;
    try {
      final started = await _channel.invokeMethod<bool>('start');
      _running = started ?? false;
      if (!_running) {
        debugPrint(
          'Oye, Luli no inició. Verifica el permiso del micrófono y el modelo '
          'android/app/src/main/assets/oye_luli.onnx.',
        );
      }
      return _running;
    } on PlatformException catch (error) {
      debugPrint('No se pudo iniciar Oye, Luli: ${error.message}');
      return false;
    } catch (error) {
      debugPrint('Error preparando Oye, Luli: $error');
      return false;
    } finally {
      _starting = false;
    }
  }

  Future<void> stop() async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<void>('stop');
    } catch (error) {
      debugPrint('No se pudo detener Oye, Luli: $error');
    } finally {
      _running = false;
    }
  }

  Future<void> dispose() async {
    if (Platform.isAndroid) {
      try {
        await _channel.invokeMethod<void>('dispose');
      } catch (error) {
        debugPrint('No se pudo liberar el detector Oye, Luli: $error');
      }
    }
    _running = false;
    _onWakeWord = null;
  }
}
