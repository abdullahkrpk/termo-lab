import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';

import '../config/app_config.dart';

typedef _SingleArgNative = Pointer<Utf8> Function(Pointer<Utf8>);
typedef _SingleArgDart = Pointer<Utf8> Function(Pointer<Utf8>);

typedef _TwoArgNative = Pointer<Utf8> Function(Pointer<Utf8>, Pointer<Utf8>);
typedef _TwoArgDart = Pointer<Utf8> Function(Pointer<Utf8>, Pointer<Utf8>);

typedef _NoArgNative = Pointer<Utf8> Function();
typedef _NoArgDart = Pointer<Utf8> Function();

typedef _FreeNative = Void Function(Pointer<Utf8>);
typedef _FreeDart = void Function(Pointer<Utf8>);

class RustEngineException implements Exception {
  const RustEngineException({
    required this.code,
    required this.message,
    this.httpStatus = 422,
  });

  final String code;
  final String message;
  final int httpStatus;

  @override
  String toString() => 'RustEngineException($code, $httpStatus): $message';
}

/// Single physics engine bridge (`v2/engine/src/ffi.rs`).
/// No TS 825 / TS 2164 / EN 442 / plumbing formulas exist in Dart.
class RustEngineFfi {
  RustEngineFfi({String? libraryPathOverride}) {
    _lib = _openLibrary(libraryPathOverride);
    _calculateProject = _lib
        .lookup<NativeFunction<_SingleArgNative>>(
          'isi_kaybi_calculate_project_json',
        )
        .asFunction<_SingleArgDart>();
    _runTool = _lib
        .lookup<NativeFunction<_TwoArgNative>>('isi_kaybi_run_tool_json')
        .asFunction<_TwoArgDart>();
    _reference = _lib
        .lookup<NativeFunction<_NoArgNative>>('isi_kaybi_reference_json')
        .asFunction<_NoArgDart>();
    _uValue = _lib
        .lookup<NativeFunction<_SingleArgNative>>('isi_kaybi_u_value_json')
        .asFunction<_SingleArgDart>();
    _freeString = _lib
        .lookup<NativeFunction<_FreeNative>>('isi_kaybi_free_string')
        .asFunction<_FreeDart>();
  }

  late final DynamicLibrary _lib;
  late final _SingleArgDart _calculateProject;
  late final _TwoArgDart _runTool;
  late final _NoArgDart _reference;
  late final _SingleArgDart _uValue;
  late final _FreeDart _freeString;

  static const int maxPayloadBytes = 256 * 1024;

  static void validatePayloadSize(String jsonInput) {
    if (utf8.encode(jsonInput).length > maxPayloadBytes) {
      throw const RustEngineException(
        code: 'PAYLOAD_TOO_LARGE',
        message: 'İstek boyutu 256 KB sınırını aşıyor.',
        httpStatus: 413,
      );
    }
  }

  static DynamicLibrary _openLibrary(String? overridePath) {
    try {
      if (overridePath != null && overridePath.isNotEmpty) {
        return DynamicLibrary.open(overridePath);
      }
      if (Platform.isAndroid) {
        return DynamicLibrary.open('libisi_kaybi_engine.so');
      }
      if (Platform.isWindows) {
        final envPath = Platform.environment['ISI_KAYBI_ENGINE_DLL'];
        final candidates = <String>[
          if (envPath != null && envPath.isNotEmpty) envPath,
          AppConfig.windowsTestDllPath,
          r'..\engine\target\release\isi_kaybi_engine.dll',
        ];
        for (final candidate in candidates) {
          if (File(candidate).existsSync()) {
            return DynamicLibrary.open(candidate);
          }
        }
        throw const RustEngineException(
          code: 'ENGINE_LIBRARY_NOT_FOUND',
          message: 'Windows Rust motor DLL dosyası bulunamadı.',
          httpStatus: 500,
        );
      }
      if (Platform.isLinux) {
        return DynamicLibrary.open('libisi_kaybi_engine.so');
      }
      return DynamicLibrary.process();
    } on RustEngineException {
      rethrow;
    } catch (_) {
      throw const RustEngineException(
        code: 'ENGINE_LIBRARY_NOT_FOUND',
        message: 'Hesap motoru yerel kütüphanesi yüklenemedi.',
        httpStatus: 500,
      );
    }
  }

  static String _encode(Map<String, dynamic> payload) {
    try {
      return jsonEncode(payload);
    } on JsonUnsupportedObjectError {
      throw const RustEngineException(
        code: 'INVALID_INPUT',
        message: 'Hesap girdilerini kontrol et. Sayılar sonlu olmalı.',
      );
    }
  }

  Map<String, dynamic> calculateProject(Map<String, dynamic> payload) {
    return _callSingle(_calculateProject, _encode(payload));
  }

  Map<String, dynamic> runTool(String toolId, Map<String, dynamic> payload) {
    if (toolId.isEmpty || toolId.length > 64 || toolId.contains('\u0000')) {
      throw const RustEngineException(
        code: 'UNKNOWN_TOOL',
        message: 'Geçersiz araç adı.',
      );
    }
    final jsonInput = _encode(payload);
    validatePayloadSize(jsonInput);
    final toolPtr = toolId.toNativeUtf8();
    final payloadPtr = jsonInput.toNativeUtf8();
    Pointer<Utf8> outPtr = nullptr;
    try {
      outPtr = _runTool(toolPtr, payloadPtr);
      return _decodeEnvelope(outPtr);
    } finally {
      calloc.free(toolPtr);
      calloc.free(payloadPtr);
      if (outPtr != nullptr) {
        _freeString(outPtr);
      }
    }
  }

  Map<String, dynamic> reference() {
    Pointer<Utf8> outPtr = nullptr;
    try {
      outPtr = _reference();
      return _decodeEnvelope(outPtr);
    } finally {
      if (outPtr != nullptr) {
        _freeString(outPtr);
      }
    }
  }

  Map<String, dynamic> uValue(Map<String, dynamic> payload) {
    return _callSingle(_uValue, _encode(payload));
  }

  Map<String, dynamic> _callSingle(_SingleArgDart fn, String jsonInput) {
    validatePayloadSize(jsonInput);
    final inputPtr = jsonInput.toNativeUtf8();
    Pointer<Utf8> outPtr = nullptr;
    try {
      outPtr = fn(inputPtr);
      return _decodeEnvelope(outPtr);
    } finally {
      calloc.free(inputPtr);
      if (outPtr != nullptr) {
        _freeString(outPtr);
      }
    }
  }

  Map<String, dynamic> _decodeEnvelope(Pointer<Utf8> ptr) {
    if (ptr == nullptr) {
      throw const RustEngineException(
        code: 'ENGINE_NULL_RESPONSE',
        message: 'Hesap motoru boş yanıt döndürdü.',
        httpStatus: 500,
      );
    }
    return decodeResponse(ptr.toDartString());
  }

  static Map<String, dynamic> decodeResponse(String raw) {
    Object? decoded;
    try {
      decoded = jsonDecode(
        raw,
        reviver: (_, value) {
          if (value is num && !value.isFinite) {
            throw const FormatException('Non-finite result');
          }
          return value;
        },
      );
    } on FormatException {
      throw const RustEngineException(
        code: 'ENGINE_INVALID_ENVELOPE',
        message: 'Hesap motoru yanıtı çözümlenemedi.',
        httpStatus: 500,
      );
    }
    if (decoded is! Map<String, dynamic>) {
      throw const RustEngineException(
        code: 'ENGINE_INVALID_ENVELOPE',
        message: 'Hesap motoru yanıtı geçersiz.',
        httpStatus: 500,
      );
    }
    if (decoded['ok'] == true) {
      final data = decoded['data'];
      if (data is Map<String, dynamic>) {
        return data;
      }
      return {'value': data};
    }
    final err = decoded['error'] as Map<String, dynamic>? ?? const {};
    throw RustEngineException(
      code: (err['error_code'] as String?) ?? 'ENGINE_ERROR',
      message:
          (err['message'] as String?) ?? 'Hesaplama sırasında hata oluştu.',
      httpStatus: (err['http_status'] as num?)?.toInt() ?? 422,
    );
  }
}
