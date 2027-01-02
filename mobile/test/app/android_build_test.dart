import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Android builds disable Kotlin incremental caches on Windows', () {
    final settings = File('android/gradle.properties')
        .readAsLinesSync()
        .map((line) => line.trim())
        .where((line) => RegExp(r'^kotlin\.incremental[\s=:]').hasMatch(line));
    expect(settings, ['kotlin.incremental=false']);
  });
}
