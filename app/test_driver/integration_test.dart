import 'dart:io';

import 'package:integration_test/integration_test_driver_extended.dart';

/// Ruan screenshot-et e testit te app/screenshots/ (për App Store).
Future<void> main() => integrationDriver(
      onScreenshot: (String name, List<int> bytes, [Map<String, Object?>? args]) async {
        final f = File('screenshots/$name.png');
        f.parent.createSync(recursive: true);
        f.writeAsBytesSync(bytes);
        return true;
      },
    );
