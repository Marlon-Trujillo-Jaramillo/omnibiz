import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:inventario_app/core/design_system/design_system.dart';
import 'package:inventario_app/core/utils/app_constants.dart';

/// Aviso discreto del demo web. No ocupa espacio fuera de `DEMO_MODE`.
class DemoBanner extends StatelessWidget {
  const DemoBanner({super.key, this.enabled = AppConstants.demoMode});

  final bool enabled;

  @override
  Widget build(BuildContext context) {
    if (!enabled) return const SizedBox.shrink();
    return const Padding(
      padding: EdgeInsets.only(bottom: OmniSpacing.sm),
      child: OmniBanner(
        tone: OmniTone.info,
        icon: LucideIcons.flaskConical,
        message: 'Demo con datos de ejemplo',
      ),
    );
  }
}
