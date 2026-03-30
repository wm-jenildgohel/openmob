import 'package:flutter/material.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:rxdart_flutter/rxdart_flutter.dart';

import '../../core/res_colors.dart';
import '../../main.dart';
import '../../services/auto_setup_service.dart';

class SetupScreen extends StatelessWidget {
  final VoidCallback onComplete;

  const SetupScreen({super.key, required this.onComplete});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ResColors.bg,
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF0B1120), ResColors.bg],
          ),
        ),
        child: Center(
          child: SizedBox(
            width: 560,
            child: ValueStreamBuilder<SetupStatus>(
              stream: autoSetupService.status$,
              builder: (context, status, child) {
                return Container(
                  padding: const EdgeInsets.all(28),
                  decoration: BoxDecoration(
                    color: ResColors.cardBg,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: ResColors.cardBorder),
                    boxShadow: const [
                      BoxShadow(
                        color: ResColors.accentGlow,
                        blurRadius: 28,
                        spreadRadius: 0,
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: ResColors.cardHighlight,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: ResColors.cardBorder),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: Image.asset(
                            'assets/openmob.png',
                            width: 72,
                            height: 72,
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      const Text(
                        'OpenMob',
                        style: TextStyle(
                          color: ResColors.textPrimary,
                          fontSize: 30,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Preparing your desktop control environment',
                        style: TextStyle(
                          color: ResColors.textSecondary,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 28),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: status.progress,
                          backgroundColor: ResColors.bgSurface,
                          color: status.phase == SetupPhase.failed
                              ? ResColors.error
                              : ResColors.accent,
                          minHeight: 8,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        status.message,
                        style: TextStyle(
                          color: status.phase == SetupPhase.failed
                              ? ResColors.error
                              : ResColors.textSecondary,
                          fontSize: 14,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 10),
                      _PhaseIndicator(phase: status.phase),
                      const SizedBox(height: 28),
                      _SetupChecklist(currentPhase: status.phase),
                      const SizedBox(height: 24),
                      if (status.phase == SetupPhase.complete)
                        ElevatedButton(
                          onPressed: status.needsRestart ? null : onComplete,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: ResColors.accent,
                            foregroundColor: ResColors.textOnAccent,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 32,
                              vertical: 14,
                            ),
                          ),
                          child: Text(
                            status.needsRestart
                                ? 'Restart app to continue'
                                : 'Get Started',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _PhaseIndicator extends StatelessWidget {
  final SetupPhase phase;
  const _PhaseIndicator({required this.phase});

  @override
  Widget build(BuildContext context) {
    if (phase == SetupPhase.complete) {
      return const Icon(Iconsax.tick_circle, color: ResColors.accent, size: 24);
    }
    if (phase == SetupPhase.failed) {
      return const Icon(Iconsax.warning_2, color: ResColors.error, size: 24);
    }
    return const SizedBox(
      width: 20,
      height: 20,
      child: CircularProgressIndicator(strokeWidth: 2, color: ResColors.accent),
    );
  }
}

class _SetupChecklist extends StatelessWidget {
  final SetupPhase currentPhase;
  const _SetupChecklist({required this.currentPhase});

  @override
  Widget build(BuildContext context) {
    final steps = [
      _Step('Check system', SetupPhase.checking),
      _Step('Android tools (ADB)', SetupPhase.installingAdb),
      _Step('MCP Server', SetupPhase.installingNode),
      _Step('AI tool configuration', SetupPhase.configuringAiTools),
      _Step('Start services', SetupPhase.startingServices),
    ];

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: ResColors.cardHighlight,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: ResColors.cardBorder),
      ),
      child: Column(
        children: steps.map((step) {
          final isDone = currentPhase.index > step.phase.index;
          final isCurrent = currentPhase == step.phase ||
              (step.phase == SetupPhase.installingNode &&
                  currentPhase == SetupPhase.buildingMcp);
          final isPending = !isDone && !isCurrent;

          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                if (isDone)
                  const Icon(Iconsax.tick_circle,
                      size: 18, color: ResColors.accent)
                else if (isCurrent)
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: ResColors.accent),
                  )
                else
                  Icon(Iconsax.record,
                      size: 18,
                      color: isPending
                          ? ResColors.textMuted
                          : ResColors.textSecondary),
                const SizedBox(width: 12),
                Text(
                  step.label,
                  style: TextStyle(
                    color: isDone
                        ? ResColors.accent
                        : isCurrent
                            ? ResColors.textPrimary
                            : ResColors.textMuted,
                    fontSize: 13,
                    fontWeight: isCurrent ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _Step {
  final String label;
  final SetupPhase phase;
  const _Step(this.label, this.phase);
}
