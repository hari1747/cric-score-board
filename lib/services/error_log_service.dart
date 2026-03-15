import 'package:flutter/foundation.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'dart:io' show Platform;
import '../main.dart';

class ErrorLogService {
  static Map<String, dynamic>? _cachedDeviceInfo;

  /// Collects device info once and caches it.
  static Future<Map<String, dynamic>> _getDeviceInfo() async {
    if (_cachedDeviceInfo != null) return _cachedDeviceInfo!;
    try {
      final plugin = DeviceInfoPlugin();
      if (Platform.isAndroid) {
        final info = await plugin.androidInfo;
        _cachedDeviceInfo = {
          'platform': 'android',
          'model': info.model,
          'brand': info.brand,
          'version': info.version.release,
          'sdk': info.version.sdkInt,
        };
      } else if (Platform.isIOS) {
        final info = await plugin.iosInfo;
        _cachedDeviceInfo = {
          'platform': 'ios',
          'model': info.utsname.machine,
          'name': info.name,
          'version': info.systemVersion,
        };
      } else {
        _cachedDeviceInfo = {'platform': Platform.operatingSystem};
      }
    } catch (e) {
      _cachedDeviceInfo = {'platform': 'unknown'};
    }
    return _cachedDeviceInfo!;
  }

  /// Log an error. Fire-and-forget — never throws.
  static void logError({
    required String errorType,
    required String message,
    String? stackTrace,
    String? screen,
  }) {
    final userId = supabase.auth.currentUser?.id;

    _getDeviceInfo().then((deviceInfo) {
      supabase.from('error_logs').insert({
        'user_id': userId,
        'error_type': errorType,
        'message': message,
        'stack_trace': stackTrace,
        'screen': screen,
        'device_info': deviceInfo,
      }).then((_) {}).catchError((e) {
        debugPrint('ErrorLog insert failed: $e');
      });
    }).catchError((e) {
      debugPrint('ErrorLog device info failed: $e');
    });
  }

  /// User-submitted issue report.
  static void reportIssue({
    required String description,
    String? screen,
  }) {
    logError(
      errorType: 'user_report',
      message: description,
      screen: screen,
    );
  }
}
