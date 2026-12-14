import 'package:flutter/material.dart';

import '../../models/workflow.dart';

class WorkflowPlatformBadge extends StatelessWidget {
  const WorkflowPlatformBadge({super.key, required this.platform});

  final WorkflowPlatform platform;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final icon = switch (platform) {
      WorkflowPlatform.android => Icons.phone_android_rounded,
      WorkflowPlatform.windows => Icons.desktop_windows_rounded,
      WorkflowPlatform.browser => Icons.language_rounded,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: colors.primary.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 15, color: colors.primary),
        const SizedBox(width: 6),
        Text(platform.label, style: TextStyle(color: colors.primary, fontWeight: FontWeight.w700, fontSize: 12)),
      ]),
    );
  }
}
