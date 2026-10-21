import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

/// Share of pixels a golden may differ by and still pass.
///
/// Goldens are recorded on one OS and checked on another (Windows locally,
/// Ubuntu in CI), where anti-aliasing of curves can differ by a few pixels.
/// Any real layout, color or content regression changes far more than this.
const _goldenTolerance = 0.005;

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  if (goldenFileComparator case final LocalFileComparator local) {
    goldenFileComparator = _TolerantComparator(
      Uri.parse('${local.basedir}flutter_test_config.dart'),
    );
  }
  await testMain();
}

class _TolerantComparator extends LocalFileComparator {
  _TolerantComparator(super.testFile);

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    final result = await GoldenFileComparator.compareLists(
      imageBytes,
      await getGoldenBytes(golden),
    );
    if (result.passed || result.diffPercent <= _goldenTolerance) {
      result.dispose();
      return true;
    }
    final error = await generateFailureOutput(result, golden, basedir);
    result.dispose();
    throw FlutterError(error);
  }
}
