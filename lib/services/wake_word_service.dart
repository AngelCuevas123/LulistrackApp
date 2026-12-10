import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:porcupine_flutter/porcupine_error.dart';
import 'package:porcupine_flutter/porcupine_manager.dart';

/// Offline wake-word listener. The custom Spanish model and Picovoice key are
/// intentionally kept outside source control.
class WakeWordService {
  WakeWordService._();

  static final WakeWordService instance = WakeWordService._();

  static const String _keywordAsset = 'assets/voice/oye_luli_android.ppn';
  static const String _spanishModelAsset = 'assets/voice/porcupine_params_es.pv';

  PorcupineManager? _manager;
  VoidCallback? _onWakeWord;
  bool _starting = false;
  bool _running = false;

  bool get isRunning => _running;

  void configure({required VoidCallback onWakeWord}) {
    _onWakeWord = onWakeWord;
  }

  Future<bool> start() async {
    if (!Platform.isAndroid) {
      debugPrint('Oye, Luli: el modelo configurado actualmente es solo para Android.');
      return false;
    }
    if (_running) return true;
    if (_starting) return false;

    final accessKey = dotenv.env['PICOVOICE_ACCESS_KEY']?.trim();
    if (accessKey == null || accessKey.isEmpty) {
      debugPrint('Oye, Luli: falta PICOVOICE_ACCESS_KEY en el .env local.');
      return false;
    }

    try {
      await rootBundle.load(_keywordAsset);
      await rootBundle.load(_spanishModelAsset);
    } catch (error) {
      debugPrint(
        'Oye, Luli aún no está configurado. Agrega el modelo .ppn y el modelo español .pv en assets/voice/: $error',
      );
      return false;
    }

    _starting = true;
    try {
      _manager ??= await PorcupineManager.fromKeywordPaths(
        accessKey,
        [_keywordAsset],
        (_) => _onWakeWord?.call(),
        modelPath: _spanishModelAsset,
        sensitivities: [0.62],
        errorCallback: (PorcupineException error) {
          debugPrint('Error de Porcupine: ${error.message}');
          _running = false;
        },
      );

      await _manager!.start();
      _running = true;
      return true;
    } catch (error) {
      debugPrint('No se pudo iniciar la detección de Oye, Luli: $error');
      _running = false;
      return false;
    } finally {
      _starting = false;
    }
  }

  Future<void> stop() async {
    if (!_running) return;
    try {
      await _manager?.stop();
    } catch (error) {
      debugPrint('No se pudo detener Porcupine limpiamente: $error');
    } finally {
      _running = false;
    }
  }

  Future<void> dispose() async {
    await stop();
    try {
      await _manager?.delete();
    } catch (error) {
      debugPrint('No se pudo liberar Porcupine: $error');
    }
    _manager = null;
    _onWakeWord = null;
  }
}
