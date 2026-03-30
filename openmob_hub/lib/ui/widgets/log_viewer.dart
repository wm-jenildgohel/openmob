import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:rxdart_flutter/rxdart_flutter.dart';

import '../../core/res_colors.dart';
import '../../main.dart';
import '../../services/log_service.dart';

final _autoScroll = BehaviorSubject<bool>.seeded(
  uiStateService.getBool('logs.auto_scroll', true),
);

class LogViewer extends StatelessWidget {
  final String? filterSource;
  final bool showHeader;

  const LogViewer({
    super.key,
    this.filterSource,
    this.showHeader = true,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showHeader) ...[
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Console', style: textTheme.titleMedium),
              const SizedBox(height: 4),
              Text(
                filterSource == null
                    ? 'Live runtime output across every active source.'
                    : 'Showing only ${filterSource!.toUpperCase()} events.',
                style: textTheme.bodySmall?.copyWith(
                  color: ResColors.textSecondary,
                ),
              ),
              const SizedBox(height: 12),
              _buildHeaderActions(context),
            ],
          ),
          const SizedBox(height: 14),
        ],
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              color: ResColors.logBg,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: ResColors.cardBorder),
            ),
            child: ValueStreamBuilder<List<LogEntry>>(
              stream: logService.logs$,
              builder: (context, logs, child) {
                final filtered = filterSource != null
                    ? logs.where((e) => e.source == filterSource).toList()
                    : logs;

                if (filtered.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 54,
                          height: 54,
                          decoration: BoxDecoration(
                            color: ResColors.cardHighlight,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: ResColors.cardBorder),
                          ),
                          child: const Icon(
                            Iconsax.document_text,
                            color: ResColors.textMuted,
                          ),
                        ),
                        const SizedBox(height: 14),
                        const Text(
                          'No log events available',
                          style: TextStyle(
                            color: ResColors.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          filterSource == null
                              ? 'Run a command or interact with the Hub to populate the console.'
                              : 'This source filter is currently quiet.',
                          style: const TextStyle(color: ResColors.muted),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  );
                }

                return _LogList(
                  entries: filtered,
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHeaderActions(BuildContext context) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        FilledButton.tonalIcon(
          onPressed: () async {
            final logs = logService.currentLogs;
            final filtered = filterSource == null
                ? logs
                : logs.where((entry) => entry.source == filterSource).toList();
            final text = _formatEntriesForClipboard(filtered);

            await Clipboard.setData(ClipboardData(text: text));
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    filtered.isEmpty
                        ? 'No visible logs to copy'
                        : 'Copied ${filtered.length} visible log lines',
                  ),
                ),
              );
            }
          },
          icon: const Icon(Iconsax.copy, size: 16),
          label: const Text('Copy Visible'),
          style: FilledButton.styleFrom(
            backgroundColor: ResColors.cardHighlight,
            foregroundColor: ResColors.textPrimary,
          ),
        ),
        ValueStreamBuilder<bool>(
          stream: _autoScroll.stream,
          builder: (context, isAutoScroll, child) {
            return FilledButton.tonalIcon(
              onPressed: () {
                final next = !isAutoScroll;
                _autoScroll.add(next);
                uiStateService.setBool('logs.auto_scroll', next);
              },
              icon: Icon(
                isAutoScroll ? Iconsax.arrow_down : Iconsax.arrow_up,
                size: 16,
              ),
              label: Text(isAutoScroll ? 'Auto-follow' : 'Manual'),
              style: FilledButton.styleFrom(
                backgroundColor: isAutoScroll
                    ? ResColors.accentSoft
                    : ResColors.cardHighlight,
                foregroundColor: isAutoScroll
                    ? ResColors.accentBright
                    : ResColors.textSecondary,
              ),
            );
          },
        ),
        OutlinedButton.icon(
          icon: const Icon(Iconsax.trash, size: 16),
          label: const Text('Clear'),
          onPressed: () => logService.clear(),
        ),
      ],
    );
  }
}

/// Log list that respects auto-scroll setting.
class _LogList extends StatefulWidget {
  final List<LogEntry> entries;
  const _LogList({required this.entries});

  @override
  State<_LogList> createState() => _LogListState();
}

class _LogListState extends State<_LogList> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollToLatest();
    });
  }

  @override
  void didUpdateWidget(_LogList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_autoScroll.value &&
        widget.entries.length != oldWidget.entries.length) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollToLatest();
      });
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Display oldest first (entries are stored newest-first)
    final reversed = widget.entries.reversed.toList();

    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.all(10),
      itemCount: reversed.length,
      itemBuilder: (context, index) {
        final entry = reversed[index];
        final isEven = index % 2 == 0;
        return _buildLogLine(entry, isEven);
      },
    );
  }

  Widget _buildLogLine(LogEntry entry, bool isEven) {
    final ts = '${entry.timestamp.hour.toString().padLeft(2, '0')}:'
        '${entry.timestamp.minute.toString().padLeft(2, '0')}:'
        '${entry.timestamp.second.toString().padLeft(2, '0')}';

    final sourceColor = switch (entry.source) {
      'mcp' => ResColors.bridged,
      'aibridge' => ResColors.connected,
      _ => ResColors.textMuted,
    };

    final messageColor = switch (entry.level) {
      LogLevel.info => ResColors.logText,
      LogLevel.warning => ResColors.logWarning,
      LogLevel.error => ResColors.logError,
      LogLevel.debug => ResColors.muted,
    };

    final (badgeColor, badgeLabel) = switch (entry.level) {
      LogLevel.info => (ResColors.connected, 'INF'),
      LogLevel.warning => (ResColors.warning, 'WRN'),
      LogLevel.error => (ResColors.error, 'ERR'),
      LogLevel.debug => (ResColors.textMuted, 'DBG'),
    };

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
      decoration: BoxDecoration(
        color: isEven
            ? Colors.transparent
            : ResColors.bgSurface.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 72,
            child: Text(
              ts,
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 11,
                color: ResColors.logTimestamp,
              ),
            ),
          ),
          Container(
            margin: const EdgeInsets.only(top: 1),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
            decoration: BoxDecoration(
              color: badgeColor.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: badgeColor.withValues(alpha: 0.3),
                width: 0.5,
              ),
            ),
            child: Text(
              badgeLabel,
              style: TextStyle(
                fontSize: 9,
                color: badgeColor,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            margin: const EdgeInsets.only(top: 1),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: sourceColor.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              entry.source,
              style: TextStyle(
                fontSize: 11,
                color: sourceColor,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              entry.message,
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 12,
                color: messageColor,
                height: 1.45,
              ),
              softWrap: true,
            ),
          ),
        ],
      ),
    );
  }

  void _scrollToLatest() {
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
    }
  }
}

String _formatEntriesForClipboard(List<LogEntry> entries) {
  final ordered = entries.reversed.toList();
  return ordered.map((entry) {
    final ts = entry.timestamp.toIso8601String();
    final level = entry.level.name.toUpperCase();
    return '[$ts] [$level] [${entry.source}] ${entry.message}';
  }).join('\n');
}
