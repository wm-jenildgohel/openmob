import 'package:flutter/material.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:rxdart_flutter/rxdart_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/res_colors.dart';
import '../../main.dart';
import '../../models/ai_tool.dart';
import '../../models/tool_status.dart';
import '../../services/update_service.dart';
import '../widgets/tool_status_card.dart';

class SystemCheckScreen extends StatelessWidget {
  const SystemCheckScreen({super.key});

  static final Uri _releasesUri =
      Uri.parse('https://github.com/wm-jenildgohel/openmob/releases');

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(28, 28, 28, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 620),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('System Check', style: textTheme.headlineSmall),
                    const SizedBox(height: 4),
                    Text(
                      'Validate local runtimes, installation health, and AI tool wiring from one desktop-grade control surface.',
                      style: textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
              OutlinedButton.icon(
                onPressed: () => autoSetupService.runAutoSetup(),
                icon: const Icon(Iconsax.magic_star, size: 16),
                label: const Text('Re-run Setup'),
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                onPressed: () {
                  systemCheckService.checkAll();
                  aiToolSetupService.detectAll();
                },
                icon: const Icon(Iconsax.refresh, size: 16),
                label: const Text('Re-check'),
              ),
            ],
          ),
          const SizedBox(height: 24),
          _buildOverviewStrip(context),
          const SizedBox(height: 24),
          _buildUpdateSection(context),
          const SizedBox(height: 32),
          _DesktopSection(
            title: 'Runtime Dependencies',
            subtitle: 'Core binaries and optional services that power the Hub.',
            child: _buildToolsSection(context),
          ),
          const SizedBox(height: 32),
          _DesktopSection(
            title: 'AI Tool Integration',
            subtitle: 'Desktop and CLI clients that can be wired to OpenMob.',
            child: _buildAiToolsSection(context),
          ),
        ],
      ),
    );
  }

  Widget _buildOverviewStrip(BuildContext context) {
    return ValueStreamBuilder<List<ToolStatus>>(
      stream: systemCheckService.tools$,
      builder: (context, tools, _) {
        final ready = tools.where((t) => t.available).length;
        final total = tools.length;

        return ValueStreamBuilder<List<AiTool>>(
          stream: aiToolSetupService.tools$,
          builder: (context, aiTools, _) {
            final configured = aiTools.where((t) => t.configured).length;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                SizedBox(
                  width: 240,
                  child: _OverviewCard(
                    icon: Iconsax.cpu_charge,
                    label: 'Runtime Ready',
                    value: total == 0 ? 'Checking' : '$ready / $total',
                    tint: ResColors.accent,
                  ),
                ),
                SizedBox(
                  width: 240,
                  child: _OverviewCard(
                    icon: Iconsax.command_square,
                    label: 'AI Tools',
                    value: '${configured} configured',
                    tint: ResColors.connected,
                  ),
                ),
                const SizedBox(
                  width: 240,
                  child: _OverviewCard(
                    icon: Iconsax.flash_circle,
                    label: 'Mode',
                    value: 'Desktop Control',
                    tint: ResColors.cta,
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildUpdateSection(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return ValueStreamBuilder<UpdateInfo>(
      stream: updateService.status$,
      builder: (context, info, child) {
        final Color statusColor;
        final IconData statusIcon;
        final String statusText;
        final String subtitle;

        switch (info.status) {
          case UpdateStatus.idle:
          case UpdateStatus.checking:
            statusColor = ResColors.textSecondary;
            statusIcon = Iconsax.refresh;
            statusText = 'Checking for updates...';
            subtitle = 'Current version: v${info.currentVersion}';
          case UpdateStatus.upToDate:
            statusColor = ResColors.connected;
            statusIcon = Iconsax.tick_circle;
            statusText = 'Up to date';
            subtitle = 'v${info.currentVersion} is the latest version';
          case UpdateStatus.available:
            statusColor = ResColors.accent;
            statusIcon = Iconsax.notification_status;
            statusText = 'Update available: v${info.latestVersion}';
            subtitle = 'Current: v${info.currentVersion}';
          case UpdateStatus.downloading:
            statusColor = ResColors.warning;
            statusIcon = Iconsax.import_1;
            statusText = 'Downloading v${info.latestVersion}...';
            subtitle = '${(info.progress * 100).toInt()}%';
          case UpdateStatus.installing:
            statusColor = ResColors.warning;
            statusIcon = Iconsax.document_download;
            statusText = 'Installing...';
            subtitle = 'Please wait';
          case UpdateStatus.error:
            statusColor = ResColors.error;
            statusIcon = Iconsax.warning_2;
            statusText = 'Update check failed';
            subtitle = info.error ?? 'Unknown error';
        }

        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: ResColors.cardBg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: info.status == UpdateStatus.available
                  ? ResColors.accent.withValues(alpha: 0.4)
                  : ResColors.cardBorder,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(statusIcon, color: statusColor, size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(statusText,
                            style: textTheme.titleSmall?.copyWith(
                              color: statusColor,
                              fontWeight: FontWeight.w600,
                            )),
                        const SizedBox(height: 2),
                        Text(subtitle,
                            style: textTheme.bodySmall?.copyWith(
                              color: ResColors.textSecondary,
                            )),
                      ],
                    ),
                  ),
                  if (info.status == UpdateStatus.available) ...[
                    if (info.downloadUrl != null)
                      ElevatedButton.icon(
                        onPressed: () => updateService.downloadAndInstall(),
                        icon: const Icon(Iconsax.import_1, size: 16),
                        label: const Text('Update Now'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: ResColors.accent,
                          foregroundColor: ResColors.textOnAccent,
                        ),
                      ),
                    const SizedBox(width: 8),
                    OutlinedButton(
                      onPressed: () async {
                        try {
                          final launched = await launchUrl(
                            _releasesUri,
                            mode: LaunchMode.externalApplication,
                          );
                          if (!launched && context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Could not open the release page',
                                ),
                              ),
                            );
                          }
                        } catch (_) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Could not open the release page',
                                ),
                              ),
                            );
                          }
                        }
                      },
                      child: const Text('View Release'),
                    ),
                  ],
                  if (info.status == UpdateStatus.upToDate ||
                      info.status == UpdateStatus.error)
                    TextButton.icon(
                      onPressed: () => updateService.checkForUpdate(),
                      icon: const Icon(Iconsax.refresh, size: 16),
                      label: const Text('Check Again'),
                    ),
                  if (info.status == UpdateStatus.idle ||
                      info.status == UpdateStatus.checking)
                    const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                ],
              ),
              if (info.status == UpdateStatus.downloading) ...[
                const SizedBox(height: 12),
                LinearProgressIndicator(
                  value: info.progress,
                  backgroundColor: ResColors.cardBorder,
                  color: ResColors.accent,
                ),
              ],
              if (info.status == UpdateStatus.available &&
                  info.releaseNotes != null &&
                  info.releaseNotes!.isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: ResColors.bg,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('What\'s new:',
                          style: textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: ResColors.textPrimary,
                          )),
                      const SizedBox(height: 4),
                      Text(
                        info.releaseNotes!.length > 300
                            ? '${info.releaseNotes!.substring(0, 300)}...'
                            : info.releaseNotes!,
                        style: textTheme.bodySmall?.copyWith(
                          color: ResColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildToolsSection(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return ValueStreamBuilder<List<ToolStatus>>(
      stream: systemCheckService.tools$,
      builder: (context, tools, child) {
        if (tools.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }

        final available = tools.where((t) => t.available).length;
        final total = tools.length;

        const requiredNames = {'ADB', 'MCP Server'};
        final required =
            tools.where((t) => requiredNames.contains(t.name)).toList();
        final optional =
            tools.where((t) => !requiredNames.contains(t.name)).toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 12,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Icon(Iconsax.cpu,
                    size: 18, color: ResColors.textSecondary),
                Text('Required Software', style: textTheme.titleMedium),
                _StatusBadge(
                  text: '$available of $total ready',
                  color:
                      available == total ? ResColors.accent : ResColors.warning,
                ),
              ],
            ),
            const SizedBox(height: 18),
            Text('REQUIRED',
                style: textTheme.titleSmall?.copyWith(
                  letterSpacing: 1.0,
                  fontSize: 11,
                )),
            const SizedBox(height: 8),
            LayoutBuilder(
              builder: (context, constraints) {
                final cardWidth = (constraints.maxWidth - 12) / 2;
                return Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: required
                      .map((t) => SizedBox(
                            width: cardWidth,
                            child: ToolStatusCard(tool: t),
                          ))
                      .toList(),
                );
              },
            ),
            if (optional.isNotEmpty) ...[
              const SizedBox(height: 24),
              Text('OPTIONAL',
                  style: textTheme.titleSmall?.copyWith(
                    letterSpacing: 1.0,
                    fontSize: 11,
                  )),
              const SizedBox(height: 8),
              LayoutBuilder(
                builder: (context, constraints) {
                  final cardWidth = (constraints.maxWidth - 12) / 2;
                  return Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: optional
                        .map((t) => SizedBox(
                              width: cardWidth,
                              child: ToolStatusCard(tool: t),
                            ))
                        .toList(),
                  );
                },
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _buildAiToolsSection(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return ValueStreamBuilder<List<AiTool>>(
      stream: aiToolSetupService.tools$,
      builder: (context, tools, child) {
        if (tools.isEmpty) return const SizedBox.shrink();

        final detected = tools.where((t) => t.detected).toList();
        final configured = tools.where((t) => t.configured).length;
        final unconfigured = detected.where((t) => !t.configured).toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 12,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Icon(Iconsax.cpu_charge,
                    size: 18, color: ResColors.textSecondary),
                Text('AI Tools', style: textTheme.titleMedium),
                _StatusBadge(
                  text: '$configured/${tools.length} configured',
                  color: configured == tools.length
                      ? ResColors.accent
                      : ResColors.warning,
                ),
                OutlinedButton.icon(
                  onPressed: () async {
                    await aiToolSetupService.installSkillFiles();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                            content: Text(
                                'Skills installed to Claude Code, Windsurf, Codex, Gemini, Antigravity, and global')),
                      );
                    }
                  },
                  icon: const Icon(Iconsax.document_code, size: 16),
                  label: const Text('Install Skills'),
                ),
                ElevatedButton.icon(
                  onPressed: () async {
                    await aiToolSetupService.installAll();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                            content: Text(
                                'Configured ${tools.length} AI tools and refreshed skills')),
                      );
                    }
                  },
                  icon: const Icon(Iconsax.magic_star, size: 16),
                  label: Text(
                      unconfigured.isNotEmpty ? 'Setup All' : 'Refresh All'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: ResColors.accent,
                    foregroundColor: ResColors.textOnAccent,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            LayoutBuilder(
              builder: (context, constraints) {
                final cardWidth = (constraints.maxWidth - 12) / 2;
                return Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: tools
                      .map((t) => SizedBox(
                            width: cardWidth,
                            child: _AiToolCard(tool: t),
                          ))
                      .toList(),
                );
              },
            ),
          ],
        );
      },
    );
  }
}

class _DesktopSection extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget child;

  const _DesktopSection({
    required this.title,
    required this.subtitle,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: ResColors.cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: ResColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 18),
          child,
        ],
      ),
    );
  }
}

class _OverviewCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color tint;

  const _OverviewCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.tint,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: ResColors.cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: ResColors.cardBorder),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: tint.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 20, color: tint),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    color: ResColors.textMuted,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: const TextStyle(
                    color: ResColors.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final String text;
  final Color color;
  const _StatusBadge({required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(
        text,
        style:
            TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600),
      ),
    );
  }
}

class _AiToolCard extends StatelessWidget {
  final AiTool tool;
  const _AiToolCard({required this.tool});

  @override
  Widget build(BuildContext context) {
    final Color statusColor;
    final IconData statusIcon;
    final String statusText;

    if (!tool.detected) {
      statusColor = ResColors.textMuted;
      statusIcon = Iconsax.minus_cirlce;
      statusText = 'Not installed';
    } else if (tool.configured) {
      statusColor = ResColors.connected;
      statusIcon = Iconsax.tick_circle;
      statusText = 'Configured';
    } else if (tool.installing) {
      statusColor = ResColors.warning;
      statusIcon = Iconsax.import_1;
      statusText = 'Configuring...';
    } else {
      statusColor = ResColors.warning;
      statusIcon = Iconsax.warning_2;
      statusText = 'Detected \u2014 not configured';
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: ResColors.cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: tool.configured
              ? ResColors.accent.withValues(alpha: 0.3)
              : ResColors.cardBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(statusIcon, color: statusColor, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  tool.name,
                  style: const TextStyle(
                    color: ResColors.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (!tool.installing)
                GestureDetector(
                  onTap: () => _handleSetup(),
                  child: MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: tool.configured
                            ? ResColors.bgSurface
                            : ResColors.accent,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child:
                          Text(tool.configured ? 'Re-configure' : 'Configure',
                              style: TextStyle(
                                color: tool.configured
                                    ? ResColors.textSecondary
                                    : ResColors.textOnAccent,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              )),
                    ),
                  ),
                ),
              if (_supportsSkillInstall(tool.name) && !tool.installing) ...[
                const SizedBox(width: 6),
                GestureDetector(
                  onTap: () => _handleSkillInstall(),
                  child: MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: ResColors.bgSurface,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Text('Install Skill',
                          style: TextStyle(
                            color: ResColors.textSecondary,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          )),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 6),
          Text(statusText, style: TextStyle(color: statusColor, fontSize: 12)),
          if (tool.configPath != null) ...[
            const SizedBox(height: 6),
            SelectableText(
              tool.configPath!,
              maxLines: 2,
              style: const TextStyle(
                color: ResColors.textMuted,
                fontSize: 11,
              ),
            ),
          ],
          if (tool.installing) ...[
            const SizedBox(height: 6),
            const LinearProgressIndicator(),
          ],
        ],
      ),
    );
  }

  Future<void> _handleSetup() async {
    switch (tool.name) {
      case 'Cursor':
        await aiToolSetupService.installCursor();
      case 'Claude Desktop':
        await aiToolSetupService.installClaudeDesktop();
      case 'Claude Code':
        await aiToolSetupService.installClaudeCode();
      case 'VS Code':
        await aiToolSetupService.installVSCode();
      case 'Windsurf':
        await aiToolSetupService.installWindsurf();
      case 'Codex CLI':
        await aiToolSetupService.installCodexCli();
      case 'Gemini CLI':
        await aiToolSetupService.installGeminiCli();
      case 'Antigravity':
        await aiToolSetupService.installAntigravity();
    }
    // Re-detect to update UI state from disk
    await aiToolSetupService.detectAll();
  }

  Future<void> _handleSkillInstall() async {
    await aiToolSetupService.installSkillForTool(tool.name);
  }

  bool _supportsSkillInstall(String toolName) {
    return switch (toolName) {
      'Claude Code' ||
      'Windsurf' ||
      'Codex CLI' ||
      'Gemini CLI' ||
      'Antigravity' => true,
      _ => false,
    };
  }
}
