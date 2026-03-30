import 'package:flutter/material.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:rxdart_flutter/rxdart_flutter.dart';

import '../../core/res_colors.dart';
import '../../main.dart';
import '../../services/log_service.dart';
import '../widgets/log_viewer.dart';

final _logFilter = BehaviorSubject<String?>.seeded(null);
final Stream<_LogsViewState> _logsViewState =
    Rx.combineLatest2<String?, List<LogEntry>, _LogsViewState>(
  _logFilter.stream,
  logService.logs$,
  (activeFilter, logs) => _LogsViewState.from(activeFilter, logs),
).asBroadcastStream();

class LogsScreen extends StatefulWidget {
  const LogsScreen({super.key});

  @override
  State<LogsScreen> createState() => _LogsScreenState();
}

class _LogsScreenState extends State<LogsScreen> {
  @override
  void initState() {
    super.initState();
    _logFilter.add(uiStateService.getString('logs.filter'));
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 28, 28, 24),
      child: StreamBuilder<_LogsViewState>(
        stream: _logsViewState,
        initialData: _LogsViewState.from(
          _logFilter.valueOrNull,
          logService.currentLogs,
        ),
        builder: (context, snapshot) {
          final state = snapshot.data ??
              _LogsViewState.from(
                _logFilter.valueOrNull,
                logService.currentLogs,
              );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Logs',
                      style: textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Review runtime output, narrow it by source, then copy the visible console when you need to share or debug.',
                      style: textTheme.bodyMedium?.copyWith(
                        color: ResColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              LayoutBuilder(
                builder: (context, constraints) {
                  final canAlignRight = constraints.maxWidth >= 760;

                  if (canAlignRight) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              _CountPill(
                                icon: Iconsax.document_text,
                                label: 'Visible',
                                value: '${state.visibleLogs.length}',
                                tint: ResColors.accent,
                              ),
                              _CountPill(
                                icon: Iconsax.warning_2,
                                label: 'Errors',
                                value: '${state.errorCount}',
                                tint: ResColors.error,
                              ),
                              _CountPill(
                                icon: Iconsax.info_circle,
                                label: 'Warnings',
                                value: '${state.warningCount}',
                                tint: ResColors.warning,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 16),
                        SizedBox(
                          width: 260,
                          child:
                              _SourceDropdown(activeFilter: state.activeFilter),
                        ),
                      ],
                    );
                  }

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          _CountPill(
                            icon: Iconsax.document_text,
                            label: 'Visible',
                            value: '${state.visibleLogs.length}',
                            tint: ResColors.accent,
                          ),
                          _CountPill(
                            icon: Iconsax.warning_2,
                            label: 'Errors',
                            value: '${state.errorCount}',
                            tint: ResColors.error,
                          ),
                          _CountPill(
                            icon: Iconsax.info_circle,
                            label: 'Warnings',
                            value: '${state.warningCount}',
                            tint: ResColors.warning,
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 260),
                        child:
                            _SourceDropdown(activeFilter: state.activeFilter),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 16),
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: ResColors.cardBg,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: ResColors.cardBorder),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: LogViewer(
                      filterSource: state.activeFilter,
                      showHeader: true,
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _LogsViewState {
  final String? activeFilter;
  final List<LogEntry> visibleLogs;
  final int errorCount;
  final int warningCount;

  const _LogsViewState({
    required this.activeFilter,
    required this.visibleLogs,
    required this.errorCount,
    required this.warningCount,
  });

  factory _LogsViewState.from(String? activeFilter, List<LogEntry> logs) {
    final visibleLogs = activeFilter == null
        ? logs
        : logs.where((entry) => entry.source == activeFilter).toList();

    return _LogsViewState(
      activeFilter: activeFilter,
      visibleLogs: visibleLogs,
      errorCount:
          visibleLogs.where((entry) => entry.level == LogLevel.error).length,
      warningCount:
          visibleLogs.where((entry) => entry.level == LogLevel.warning).length,
    );
  }
}

class _CountPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color tint;

  const _CountPill({
    required this.icon,
    required this.label,
    required this.value,
    required this.tint,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: ResColors.cardHighlight,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: ResColors.cardBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: tint),
          const SizedBox(width: 8),
          Text(
            label,
            style: const TextStyle(
              color: ResColors.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            value,
            style: TextStyle(
              color: tint,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _SourceDropdown extends StatelessWidget {
  final String? activeFilter;

  const _SourceDropdown({
    required this.activeFilter,
  });

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<String?>(
      initialValue: activeFilter,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: 'Source',
        prefixIcon: const Icon(Iconsax.filter, size: 18),
        filled: true,
        fillColor: ResColors.cardHighlight,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: ResColors.cardBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: ResColors.cardBorder),
        ),
      ),
      dropdownColor: ResColors.bgElevated,
      items: const [
        DropdownMenuItem<String?>(
          value: null,
          child: Text('All Sources'),
        ),
        DropdownMenuItem<String?>(
          value: 'hub',
          child: Text('Hub'),
        ),
        DropdownMenuItem<String?>(
          value: 'mcp',
          child: Text('MCP'),
        ),
        DropdownMenuItem<String?>(
          value: 'aibridge',
          child: Text('AiBridge'),
        ),
      ],
      onChanged: (value) {
        _logFilter.add(value);
        uiStateService.setString('logs.filter', value);
      },
    );
  }
}
