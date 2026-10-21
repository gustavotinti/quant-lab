import 'package:flutter/foundation.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'src/app.dart';
import 'src/native_overrides.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  runApp(
    ProviderScope(
      // `kIsWeb` is a compile-time constant, so the Firebase wiring is
      // tree-shaken out of the web build entirely.
      overrides: [if (!kIsWeb) ...nativeOverrides()],
      child: const QuantLabApp(),
    ),
  );

  // Flutter Web renders to a canvas; without this the embedded demo is
  // invisible to screen readers, Ctrl+F and automated audits. Must run AFTER
  // runApp: called earlier, the web engine keeps its "Enable accessibility"
  // placeholder and never builds the semantics tree.
  if (kIsWeb) SemanticsBinding.instance.ensureSemantics();
}
