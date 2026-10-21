import 'package:flutter/material.dart';

import 'core/theme/app_theme.dart';
import 'features/dashboard/presentation/dashboard_page.dart';

class QuantLabApp extends StatelessWidget {
  const QuantLabApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'QuantLab',
    debugShowCheckedModeBanner: false,
    theme: buildAppTheme(),
    home: const DashboardPage(),
  );
}
