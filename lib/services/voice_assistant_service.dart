import 'package:flutter_tts/flutter_tts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:speech_to_text/speech_to_text.dart';

typedef VoiceCommandCallback = Future<void> Function(String command);
typedef VoiceSessionChanged = void Function(bool active);
typedef VoiceTranscriptChanged = void Function(String transcript);

class VoiceAssistantService {
  VoiceAssistantService._();

  static final VoiceAssistantService instance = VoiceAssistantService._();

  final SpeechToText _speech = SpeechToText();
  final FlutterTts _tts = FlutterTts();

  bool _initialized = false;
  bool _isListening = false;
  bool _sessionActive = false;
  bool _processingCommand = false;
  bool _isSpeaking = false;
  bool _startingListening = false;
  bool _resumeAfterCommand = false;
  VoiceCommandCallback? _onCommand;
  VoiceSessionChanged? _onSessionChanged;
  VoiceTranscriptChanged? _onTranscriptChanged;

  bool get isListening => _isListening;
  bool get isSessionActive => _sessionActive;
  bool get isSpeaking => _isSpeaking;

  void _notifySessionChanged() => _onSessionChanged?.call(_sessionActive);

  Future<bool> initialize() async {
    if (_initialized) return true;
    try {
      final available = await _speech.initialize(
        onStatus: (status) {
          _isListening = status == 'listening';
          if (status == 'done' && _sessionActive && !_processingCommand) {
            _sessionActive = false;
            _isListening = false;
            _notifySessionChanged();
          }
        },
        onError: (_) {
          _isListening = false;
          _sessionActive = false;
          _notifySessionChanged();
        },
      );
      if (!available) return false;

      await _tts.setLanguage('es-MX');
      await _tts.setSpeechRate(0.48);
      await _tts.setPitch(1.0);
      await _tts.awaitSpeakCompletion(true);
      _initialized = true;
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> startListening({
    required VoiceCommandCallback onCommand,
    VoiceSessionChanged? onSessionChanged,
    VoiceTranscriptChanged? onTranscriptChanged,
  }) async {
    if (_startingListening || _processingCommand || _isSpeaking) return false;
    _startingListening = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!(prefs.getBool('immersive_voice_assistant_enabled') ?? false)) {
        return false;
      }

      if (!await initialize()) return false;
      _onCommand = onCommand;
      _onSessionChanged = onSessionChanged;
      _onTranscriptChanged = onTranscriptChanged;

      if (_speech.isListening) return true;
      _sessionActive = true;
      _notifySessionChanged();
      final started = await _listenOnce();
      if (!started) {
        _sessionActive = false;
        _isListening = false;
        _notifySessionChanged();
      }
      return started;
    } finally {
      _startingListening = false;
    }
  }

  Future<bool> _listenOnce() async {
    if (!_sessionActive || _processingCommand || _isSpeaking || _speech.isListening) {
      return false;
    }
    try {
      await _speech.listen(
        localeId: 'es_MX',
        listenFor: const Duration(seconds: 18),
        pauseFor: const Duration(seconds: 3),
        partialResults: true,
        cancelOnError: true,
        onResult: (result) {
          final words = result.recognizedWords.trim();
          if (words.isNotEmpty) _onTranscriptChanged?.call(words);
          if (result.finalResult && words.isNotEmpty && !_processingCommand) {
            _processCommand(words);
          }
        },
      );
      _isListening = _speech.isListening;
      return _isListening;
    } catch (_) {
      _isListening = false;
      _sessionActive = false;
      _notifySessionChanged();
      return false;
    }
  }

  Future<void> _processCommand(String command) async {
    if (_processingCommand) return;
    _processingCommand = true;
    _sessionActive = false;
    _isListening = false;
    _notifySessionChanged();
    try {
      if (_speech.isListening) await _speech.stop();
      await _onCommand?.call(command);
    } catch (_) {
      // La pantalla presenta el mensaje de error correspondiente.
    } finally {
      _processingCommand = false;
      if (_resumeAfterCommand) {
        _resumeAfterCommand = false;
        _sessionActive = true;
        _notifySessionChanged();
        await _listenOnce();
      }
    }
  }

  void resumeListeningAfterCommand() {
    if (_processingCommand) {
      _resumeAfterCommand = true;
      return;
    }
    if (_onCommand != null) {
      startListening(
        onCommand: _onCommand!,
        onSessionChanged: _onSessionChanged,
        onTranscriptChanged: _onTranscriptChanged,
      );
    }
  }

  Future<void> stopListening() async {
    _sessionActive = false;
    _isListening = false;
    _notifySessionChanged();
    try {
      if (_speech.isListening) await _speech.stop();
    } catch (_) {
      // El micrófono ya puede haberse detenido por el sistema operativo.
    }
  }

  Future<void> speak(String message) async {
    if (message.trim().isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    if (!(prefs.getBool('immersive_voice_assistant_enabled') ?? false)) return;

    await stopListening();
    if (!await initialize()) return;
    try {
      _isSpeaking = true;
      await _tts.stop();
      await _tts.speak(message);
    } finally {
      _isSpeaking = false;
    }
  }

  Future<void> dispose() async {
    await stopListening();
    try {
      await _tts.stop();
    } catch (_) {}
    _onCommand = null;
    _onSessionChanged = null;
    _onTranscriptChanged = null;
  }
}
