import 'package:flutter/foundation.dart';

/// Activación automática temporalmente deshabilitada.
///
/// El asistente manual de Luli sigue utilizando speech_to_text y flutter_tts.
/// Esta implementación conserva la API para no afectar las pantallas que
/// detienen o intentan reanudar la escucha automática.
class WakeWordService {
  WakeWordService._();

  static final WakeWordService instance = WakeWordService._();

  bool get isRunning => false;

  void configure({required VoidCallback onWakeWord}) {
    // Reservado para una futura implementación de activación local.
  }

  Future<bool> start() async {
    debugPrint(
      'Oye, Luli: la activación automática está temporalmente deshabilitada.',
    );
    return false;
  }

  Future<void> stop() async {}

  Future<void> dispose() async {}
}
