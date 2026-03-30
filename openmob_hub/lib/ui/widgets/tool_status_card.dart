import 'package:flutter/material.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';

import '../../core/res_colors.dart';
import '../../main.dart';
import '../../models/tool_status.dart';

class ToolStatusCard extends StatelessWidget {
  final ToolStatus tool;

  const ToolStatusCard({super.key, required this.tool});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: tool.available
                        ? ResColors.accentSoft
                        : ResColors.bgSurface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: ResColors.cardBorder),
                  ),
                  child: Icon(
                    tool.installing
                        ? Iconsax.import_1
                        : tool.available
                            ? Iconsax.tick_circle
                            : Iconsax.close_circle,
                    color: tool.installing
                        ? ResColors.warning
                        : tool.available
                            ? ResColors.connected
                            : ResColors.error,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    tool.name,
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: ResColors.textPrimary,
                      fontSize: 14,
                    ),
                  ),
                ),
                if (!tool.available && tool.canAutoInstall && !tool.installing)
                  TextButton.icon(
                    onPressed: () => _handleInstall(context),
                    icon: const Icon(Iconsax.import_1, size: 16),
                    label: const Text('Install'),
                    style: TextButton.styleFrom(
                      foregroundColor: ResColors.connected,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            if (tool.installing) ...[
              LinearProgressIndicator(
                value: tool.installProgress > 0 ? tool.installProgress : null,
                backgroundColor: ResColors.surface,
                color: ResColors.connected,
              ),
              const SizedBox(height: 4),
              Text(
                'Installing...',
                style: textTheme.bodySmall?.copyWith(color: ResColors.warning),
              ),
            ] else if (tool.available) ...[
              Text(
                tool.version ?? 'Ready',
                style: textTheme.bodySmall?.copyWith(
                  color: ResColors.connected,
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ] else if (tool.installHint.isNotEmpty) ...[
              Text(
                tool.canAutoInstall
                    ? 'Not installed — click Install'
                    : tool.installHint,
                style: textTheme.bodySmall?.copyWith(color: ResColors.muted),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _handleInstall(BuildContext context) {
    switch (tool.name) {
      case 'ADB':
        systemCheckService.installAdb();
      case 'MCP Server':
        systemCheckService.installNode();
      case 'AiBridge':
        systemCheckService.installAiBridge();
    }
  }
}
