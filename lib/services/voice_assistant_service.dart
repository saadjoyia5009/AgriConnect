import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;
import 'package:speech_to_text/speech_to_text.dart';

class VoiceAssistantService {
  final SpeechToText _speechToText = SpeechToText();

  bool _isInitialized = false;
  bool _starting = false;

  String _lastRecognizedText = '';
  bool _finalResultReceived = false;

  bool get isListening => _speechToText.isListening;

  bool get isAvailable => _isInitialized;

  String get lastRecognizedText => _lastRecognizedText;

  bool get finalResultReceived => _finalResultReceived;

  Future<bool> initialize({
    void Function(String message)? onError,
    void Function(String status)? onStatus,
  }) async {
    if (_isInitialized) {
      return true;
    }

    try {
      _isInitialized = await _speechToText.initialize(
        onError: (error) {
          if (kDebugMode) {
            debugPrint('Speech recognition error.');
          }

          // -----------------------------------------------------
          // Ignore non-fatal error_no_match directly at SDK level
          // -----------------------------------------------------
          if (error.errorMsg == 'error_no_match') {
            return;
          }

          onError?.call(
            error.errorMsg,
          );
        },
        onStatus: (status) {
          onStatus?.call(
            status,
          );
        },
      );

      return _isInitialized;
    } catch (e) {
      _isInitialized = false;

      if (kDebugMode) {
        debugPrint('Speech initialization failed.');
      }

      onError?.call(
        e.toString(),
      );

      return false;
    }
  }

  Future<bool> startListening({
    required void Function(String text) onResult,
    required String localeId,
    void Function(String text)? onFinalResult,
    void Function(String message)? onError,
    void Function(String status)? onStatus,
  }) async {
    // ---------------------------------------------------------
    // Prevent overlapping starts
    // ---------------------------------------------------------
    if (_starting) {
      if (kDebugMode) {
        debugPrint('Speech start already in progress.');
      }
      return false;
    }

    // ---------------------------------------------------------
    // Do not start another active session
    // ---------------------------------------------------------
    if (_speechToText.isListening) {
      if (kDebugMode) {
        debugPrint('Speech session already active.');
      }
      return true;
    }

    _starting = true;

    // Reset previous recognition state
    _lastRecognizedText = '';
    _finalResultReceived = false;

    try {
      final initialized = await initialize(
        onError: onError,
        onStatus: onStatus,
      );

      if (!initialized) {
        onError?.call(
          'Speech recognition is not available.',
        );
        return false;
      }

      // ---------------------------------------------------------
      // Check again after initialization
      // ---------------------------------------------------------
      if (_speechToText.isListening) {
        return true;
      }

      // Give Android speech service a moment to settle
      await Future.delayed(
        const Duration(milliseconds: 400),
      );

      if (kDebugMode) {
        debugPrint('Starting speech session.');
      }

      await _speechToText.listen(
        onResult: (result) {
          final text = result.recognizedWords.trim();

          // -----------------------------------------------------
          // Always remember latest recognized text
          // -----------------------------------------------------
          if (text.isNotEmpty) {
            _lastRecognizedText = text;
            onResult(text);
          }

          // -----------------------------------------------------
          // Native final result
          // -----------------------------------------------------
          if (result.finalResult && text.isNotEmpty) {
            if (_finalResultReceived) {
              if (kDebugMode) {
                debugPrint('Duplicate speech result ignored.');
              }
              return;
            }

            _finalResultReceived = true;

            onFinalResult?.call(text);
          }
        },

        localeId: localeId,

        partialResults: true,

        cancelOnError: false,

        // -----------------------------------------------------
        // Longer listening parameters
        // -----------------------------------------------------
        listenFor: const Duration(
          seconds: 30,
        ),

        pauseFor: const Duration(
          seconds: 6,
        ),
      );

      return true;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Speech start failed.');
      }

      onError?.call(
        e.toString(),
      );

      return false;
    } finally {
      _starting = false;
    }
  }

  // =========================================================
  // STOP LISTENING
  // =========================================================

  Future<String?> stopListening() async {
    final text = _lastRecognizedText.trim();

    if (kDebugMode) {
      debugPrint('Stopping speech session.');
    }

    if (_speechToText.isListening) {
      try {
        await _speechToText.stop();

        await Future.delayed(
          const Duration(
            milliseconds: 150,
          ),
        );
      } catch (_) {
        if (kDebugMode) {
          debugPrint('Speech stop failed.');
        }
      }
    }

    if (text.isNotEmpty) {
      return text;
    }

    return null;
  }

  // =========================================================
  // CANCEL
  // =========================================================

  Future<void> cancelListening() async {
    try {
      if (_speechToText.isListening) {
        if (kDebugMode) {
          debugPrint('Cancelling speech session.');
        }

        await _speechToText.cancel();
      }

      _lastRecognizedText = '';
      _finalResultReceived = false;
    } catch (_) {
      if (kDebugMode) {
        debugPrint('Speech cancellation failed.');
      }
    }
  }

  // =========================================================
  // DISPOSE
  // =========================================================

  Future<void> dispose() async {
    try {
      await _speechToText.cancel();
    } catch (_) {}

    _isInitialized = false;
    _starting = false;

    _lastRecognizedText = '';
    _finalResultReceived = false;
  }
}