import 'package:flutter/material.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:rxdart_flutter/rxdart_flutter.dart';

import '../../core/res_colors.dart';
import '../../main.dart';
import '../../models/device.dart';
import '../../models/process_info.dart';
import '../widgets/pulse_dot.dart';
import '../widgets/sidebar.dart';
import 'home_screen.dart';
import 'logs_screen.dart';
import 'system_check_screen.dart';

final _navIndex = BehaviorSubject<int>.seeded(0);
final Stream<_DashboardState> _dashboardState =
    Rx.combineLatest3<List<Device>, ProcessInfo, ProcessInfo, _DashboardState>(
  deviceManager.devices$,
  processManager.mcpStatus$,
  processManager.bridgeStatus$,
  (devices, mcp, bridge) => _DashboardState(
    devices: devices,
    mcp: mcp,
    bridge: bridge,
  ),
).asBroadcastStream();

class DashboardShell extends StatefulWidget {
  const DashboardShell({super.key});

  @override
  State<DashboardShell> createState() => _DashboardShellState();
}

class _DashboardShellState extends State<DashboardShell> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ResColors.bg,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isNarrow = constraints.maxWidth < 900;

          return ValueStreamBuilder<int>(
            stream: _navIndex.stream,
            builder: (context, index, child) {
              return Row(
                children: [
                  Sidebar(
                    selectedIndex: index,
                    onDestinationSelected: (i) => _navIndex.add(i),
                    compact: isNarrow,
                  ),
                  Expanded(
                    child: _PageStack(index: index),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

class _PageStack extends StatelessWidget {
  final int index;
  const _PageStack({required this.index});

  @override
  Widget build(BuildContext context) {
    return IndexedStack(
      index: index,
      children: const [
        RepaintBoundary(child: _DashboardContent()),
        RepaintBoundary(child: HomeScreen()),
        RepaintBoundary(child: LogsScreen()),
        RepaintBoundary(child: SystemCheckScreen()),
      ],
    );
  }
}

class _DashboardContent extends StatelessWidget {
  const _DashboardContent();

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 28, 28, 24),
      child: StreamBuilder<_DashboardState>(
        stream: _dashboardState,
        initialData: _DashboardState(
          devices: deviceManager.devices$.valueOrNull ?? const [],
          mcp: processManager.mcpStatus$.valueOrNull ??
              const ProcessInfo(name: 'MCP Server'),
          bridge: processManager.bridgeStatus$.valueOrNull ??
              const ProcessInfo(name: 'AiBridge'),
        ),
        builder: (context, snapshot) {
          final state = snapshot.data!;

          return SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 16,
                  runSpacing: 12,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 640),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Dashboard',
                            style: textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Start here, then jump straight into the area you need.',
                            style: textTheme.bodyMedium?.copyWith(
                              color: ResColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    _StatusPill(state: state),
                  ],
                ),
                const SizedBox(height: 20),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    _SummaryCard(
                      title: 'Devices',
                      value: state.deviceSummary,
                      caption: state.devices.isEmpty
                          ? 'Open devices to add or connect one'
                          : 'Open devices',
                      icon: Iconsax.mobile,
                      tint: ResColors.accent,
                      onTap: () => _navIndex.add(1),
                    ),
                    _SummaryCard(
                      title: 'Setup',
                      value: state.setupSummary,
                      caption: 'Open system check',
                      icon: Iconsax.setting_4,
                      tint: state.setupColor,
                      onTap: () => _navIndex.add(3),
                    ),
                    _SummaryCard(
                      title: 'Attention',
                      value: state.attentionSummary,
                      caption:
                          state.needsAttention ? 'Open logs' : 'Nothing urgent',
                      icon: Iconsax.warning_2,
                      tint: state.attentionColor,
                      onTap: () => _navIndex.add(2),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final wide = constraints.maxWidth >= 980;

                    if (wide) {
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            flex: 3,
                            child: _PrimaryActionCard(state: state),
                          ),
                          const SizedBox(width: 18),
                          Expanded(
                            flex: 2,
                            child: _QuickLinksCard(state: state),
                          ),
                        ],
                      );
                    }

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _PrimaryActionCard(state: state),
                        const SizedBox(height: 18),
                        _QuickLinksCard(state: state),
                      ],
                    );
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _DashboardState {
  final List<Device> devices;
  final ProcessInfo mcp;
  final ProcessInfo bridge;

  const _DashboardState({
    required this.devices,
    required this.mcp,
    required this.bridge,
  });

  bool get ready => mcp.status == ProcessStatus.running;
  bool get needsAttention =>
      mcp.status != ProcessStatus.running ||
      devices.isEmpty ||
      bridge.status == ProcessStatus.error;

  String get overallLabel {
    if (mcp.status != ProcessStatus.running) return 'Setup needed';
    if (devices.isEmpty) return 'Waiting for a device';
    if (bridge.status == ProcessStatus.error)
      return 'Something needs attention';
    return 'Ready to use';
  }

  Color get overallColor {
    if (mcp.status != ProcessStatus.running) return ResColors.error;
    if (devices.isEmpty) return ResColors.warning;
    if (bridge.status == ProcessStatus.error) return ResColors.warning;
    return ResColors.connected;
  }

  String get deviceSummary {
    if (devices.isEmpty) return 'No devices';
    if (devices.length == 1) return '1 device';
    return '${devices.length} devices';
  }

  String get setupSummary {
    return switch (mcp.status) {
      ProcessStatus.running => 'Ready',
      ProcessStatus.starting => 'Starting',
      ProcessStatus.error => 'Needs fixing',
      ProcessStatus.stopped => 'Not started',
    };
  }

  Color get setupColor {
    return switch (mcp.status) {
      ProcessStatus.running => ResColors.connected,
      ProcessStatus.starting => ResColors.warning,
      ProcessStatus.error => ResColors.error,
      ProcessStatus.stopped => ResColors.textMuted,
    };
  }

  String get attentionSummary {
    var count = 0;
    if (mcp.status != ProcessStatus.running) count++;
    if (devices.isEmpty) count++;
    if (bridge.status == ProcessStatus.error) count++;
    if (count == 0) return 'All good';
    if (count == 1) return '1 item';
    return '$count items';
  }

  Color get attentionColor =>
      needsAttention ? ResColors.warning : ResColors.connected;
}

class _StatusPill extends StatelessWidget {
  final _DashboardState state;
  const _StatusPill({required this.state});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      decoration: BoxDecoration(
        color: ResColors.cardHighlight,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: state.overallColor.withValues(alpha: 0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          PulseDot(color: state.overallColor, size: 8, animate: true),
          const SizedBox(width: 8),
          Text(
            state.overallLabel,
            style: TextStyle(
              color: state.overallColor,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final String title;
  final String value;
  final String caption;
  final IconData icon;
  final Color tint;
  final VoidCallback onTap;

  const _SummaryCard({
    required this.title,
    required this.value,
    required this.caption,
    required this.icon,
    required this.tint,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 220,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Ink(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: ResColors.cardBg,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: ResColors.cardBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: tint.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 17, color: tint),
              ),
              const SizedBox(height: 12),
              Text(
                value,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: ResColors.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 4),
              Text(
                title,
                style: const TextStyle(
                  color: ResColors.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                caption,
                style: const TextStyle(
                  color: ResColors.textMuted,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PrimaryActionCard extends StatelessWidget {
  final _DashboardState state;
  const _PrimaryActionCard({required this.state});

  @override
  Widget build(BuildContext context) {
    final title =
        state.devices.isEmpty ? 'Open devices' : 'Continue with devices';
    final subtitle = state.devices.isEmpty
        ? 'Connect a phone, emulator, or simulator first.'
        : 'Use the devices area to inspect and control what is connected.';

    return Container(
      decoration: BoxDecoration(
        color: ResColors.cardBg,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: ResColors.cardBorder),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Next Best Step',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 8),
            Text(
              subtitle,
              style: const TextStyle(
                color: ResColors.textSecondary,
                fontSize: 13,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: () => _navIndex.add(1),
              icon: const Icon(Iconsax.arrow_right_3, size: 16),
              label: Text(title),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickLinksCard extends StatelessWidget {
  final _DashboardState state;
  const _QuickLinksCard({required this.state});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: ResColors.cardBg,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: ResColors.cardBorder),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Shortcuts',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Jump straight to the part of the app you need.',
              style: TextStyle(
                color: ResColors.textSecondary,
                fontSize: 13,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 16),
            _ShortcutTile(
              title: 'Logs',
              subtitle: 'Review recent activity and copy messages',
              icon: Iconsax.receipt_text,
              tint: ResColors.warning,
              onTap: () => _navIndex.add(2),
            ),
            const SizedBox(height: 10),
            _ShortcutTile(
              title: 'System Check',
              subtitle: 'Check setup and fix connection issues',
              icon: Iconsax.setting_4,
              tint: state.setupColor,
              onTap: () => _navIndex.add(3),
            ),
          ],
        ),
      ),
    );
  }
}

class _ShortcutTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color tint;
  final VoidCallback onTap;

  const _ShortcutTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.tint,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Ink(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: tint.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: tint.withValues(alpha: 0.18)),
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: tint.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 16, color: tint),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: tint,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: ResColors.textSecondary,
                      fontSize: 12,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Icon(
              Iconsax.arrow_right_3,
              size: 16,
              color: ResColors.textMuted,
            ),
          ],
        ),
      ),
    );
  }
}
