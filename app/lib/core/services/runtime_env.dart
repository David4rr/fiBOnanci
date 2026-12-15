import 'dart:io';
import 'package:flutter/foundation.dart';

/// Centralized, web-safe runtime environment checks.
class RuntimeEnv {
  RuntimeEnv._();

  static bool get isFlutterTest => !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');
  static bool get isWebOrTest => kIsWeb || isFlutterTest;
  static bool get isAndroidOrTest => !kIsWeb && (Platform.isAndroid || isFlutterTest);
}
