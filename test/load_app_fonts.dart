import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Loads the app's font manifest plus MaterialIcons.
///
/// `flutter test` passes `--use-test-fonts`, so Icon glyphs render as tofu
/// until MaterialIcons is registered with [FontLoader].
Future<void> loadAppFonts() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  try {
    final raw = await rootBundle.loadString('FontManifest.json');
    final families = json.decode(raw) as List<dynamic>;
    for (final entry in families) {
      final map = entry as Map<String, dynamic>;
      final family = map['family'] as String;
      final loader = FontLoader(family);
      for (final font in map['fonts'] as List<dynamic>) {
        final asset = (font as Map<String, dynamic>)['asset'] as String;
        loader.addFont(rootBundle.load(asset));
      }
      await loader.load();
    }
  } catch (_) {
    // The manifest is absent in some test hosts. The file fallback covers icons.
  }
  final icons = _materialIconsFile();
  if (icons != null) {
    final bytes = await icons.readAsBytes();
    final loader = FontLoader('MaterialIcons')
      ..addFont(Future<ByteData>.value(ByteData.sublistView(bytes)));
    await loader.load();
  }
}

File? _materialIconsFile() {
  final roots = <String>[
    Platform.environment['FLUTTER_ROOT'] ?? '',
    '${Platform.environment['HOME'] ?? ''}/flutter',
  ];
  const relative =
      'bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf';
  for (final root in roots) {
    if (root.isEmpty) continue;
    final file = File('$root/$relative');
    if (file.existsSync()) return file;
  }
  return null;
}
