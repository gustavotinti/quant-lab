import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'surface_card.dart';

/// A card holding one muted sentence: empty states and informational notes.
class InfoBox extends StatelessWidget {
  const InfoBox(this.text, {super.key, this.icon});

  final String text;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final label = Text(text, style: TextStyle(color: colors.dim, fontSize: 13));
    return SurfaceCard(
      padding: const EdgeInsets.all(16),
      child: icon == null
          ? label
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, size: 17, color: colors.dim),
                const SizedBox(width: 10),
                Expanded(child: label),
              ],
            ),
    );
  }
}
