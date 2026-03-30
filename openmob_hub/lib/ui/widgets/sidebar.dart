import 'package:flutter/material.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import '../../core/res_colors.dart';
import '../../main.dart';

class Sidebar extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final bool compact;

  const Sidebar({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
    this.compact = false,
  });

  static final _items = [
    _NavItem(Iconsax.element_4, 'Dashboard'),
    _NavItem(Iconsax.mobile, 'Devices'),
    _NavItem(Iconsax.receipt_text, 'Logs'),
    _NavItem(Iconsax.setting_4, 'System'),
  ];

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOutCubic,
      width: compact ? 72 : 98,
      decoration: BoxDecoration(
        color: ResColors.sidebar,
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF09111F), ResColors.sidebar],
        ),
        border: Border(
          right: BorderSide(color: ResColors.borderSubtle, width: 1),
        ),
      ),
      child: Column(
        children: [
          const SizedBox(height: 18),
          // Logo
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: ResColors.cardHighlight,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: ResColors.cardBorder),
              boxShadow: const [
                BoxShadow(
                  color: ResColors.accentGlow,
                  blurRadius: 18,
                  spreadRadius: 1,
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.asset(
                'assets/openmob.png',
                width: 38,
                height: 38,
                fit: BoxFit.cover,
              ),
            ),
          ),
          if (!compact) ...[
            const SizedBox(height: 10),
            const Text(
              'OpenMob',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: ResColors.textPrimary,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 3),
            const Text(
              'CONTROL CENTER',
              style: TextStyle(
                fontSize: 8,
                fontWeight: FontWeight.w600,
                color: ResColors.textMuted,
                letterSpacing: 1.1,
              ),
            ),
          ],
          SizedBox(height: compact ? 18 : 26),
          const Divider(indent: 16, endIndent: 16),
          const SizedBox(height: 8),
          // Nav items
          Expanded(
            child: ListView.builder(
              itemCount: _items.length,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              itemBuilder: (context, index) {
                final item = _items[index];
                final isSelected = index == selectedIndex;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _SidebarButton(
                    icon: item.icon,
                    label: item.label,
                    isSelected: isSelected,
                    onTap: () => onDestinationSelected(index),
                  ),
                );
              },
            ),
          ),
          // Version badge at bottom — reads from UpdateService
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 14),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: ResColors.cardHighlight,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: ResColors.cardBorder),
              ),
              child: Text(
                'v${updateService.currentVersion}',
                style: const TextStyle(
                  fontSize: 10,
                  color: ResColors.textMuted,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NavItem {
  final IconData icon;
  final String label;
  const _NavItem(this.icon, this.label);
}

class _SidebarButton extends StatefulWidget {
  final IconData icon;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _SidebarButton({
    required this.icon,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  State<_SidebarButton> createState() => _SidebarButtonState();
}

class _SidebarButtonState extends State<_SidebarButton> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    final bgColor = widget.isSelected
        ? ResColors.sidebarActive
        : _hovering
            ? ResColors.bgSurface.withValues(alpha: 0.5)
            : Colors.transparent;

    final iconColor = widget.isSelected
        ? ResColors.sidebarIconActive
        : _hovering
            ? ResColors.textSecondary
            : ResColors.sidebarIcon;

    final textColor =
        widget.isSelected ? ResColors.textPrimary : ResColors.textMuted;

    return MouseRegion(
      onEnter: (_) => setState(() => _hovering = true),
      onExit: (_) => setState(() => _hovering = false),
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(12),
            border: widget.isSelected
                ? Border.all(color: ResColors.accent.withValues(alpha: 0.28))
                : null,
            boxShadow: widget.isSelected
                ? const [
                    BoxShadow(
                      color: ResColors.accentGlow,
                      blurRadius: 18,
                      spreadRadius: 0,
                    ),
                  ]
                : null,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(widget.icon, size: 22, color: iconColor),
              const SizedBox(height: 6),
              Text(
                widget.label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight:
                      widget.isSelected ? FontWeight.w600 : FontWeight.w400,
                  color: textColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
