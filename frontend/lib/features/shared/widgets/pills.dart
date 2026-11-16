/// Pills, badges, and the craving-chips row.
library;

import "package:flutter/material.dart";
import "package:google_fonts/google_fonts.dart";

import "../../../core/theme/app_colors.dart";
import "../../../core/theme/app_tokens.dart";

/// `.badge` — orange ribbon on photos (white variant = badge-outline).
class PhotoBadge extends StatelessWidget {
  const PhotoBadge({super.key, required this.text, this.outline = false});

  final String text;
  final bool outline;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: outline ? Colors.white : AppColors.brand,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Text(
        text.toUpperCase(),
        style: GoogleFonts.plusJakartaSans(
          fontSize: outline ? 9.5 : 10.5,
          fontWeight: FontWeight.w800,
          letterSpacing: .06,
          color: outline ? AppColors.brand : Colors.white,
        ),
      ),
    );
  }
}

/// `.tag-pill` — white pill on mini dish photos.
class TagPill extends StatelessWidget {
  const TagPill({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        boxShadow: AppShadows.soft,
      ),
      child: Text(
        text.toUpperCase(),
        style: GoogleFonts.plusJakartaSans(
          fontSize: 9.5,
          fontWeight: FontWeight.w800,
          letterSpacing: .06,
          color: AppColors.brand,
        ),
      ),
    );
  }
}

/// Status badges used on order cards / portal lists.
class StatusPill extends StatelessWidget {
  const StatusPill({
    super.key,
    required this.label,
    required this.color,
    this.small = false,
  });

  final String label;
  final Color color;
  final bool small;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
          horizontal: small ? 9 : 12, vertical: small ? 4 : 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: color.withValues(alpha: 0.35), width: 1),
      ),
      child: Text(
        label,
        style: GoogleFonts.plusJakartaSans(
          fontSize: small ? 10.5 : 12,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }
}

/// `.chip` / `.chip.on` — craving filter chips with emoji + label.
class CravingChip extends StatefulWidget {
  const CravingChip({
    super.key,
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<CravingChip> createState() => _CravingChipState();
}

class _CravingChipState extends State<CravingChip> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final on = widget.selected;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: Align(
          // widthFactor/heightFactor make the chip hug its label. A
          // Container with a non-null `alignment` on its own is greedy
          // and stretches across the whole row - the owner portal's
          // status filters rendered as full-width stacked bars because
          // of it.
          alignment: Alignment.center,
          widthFactor: 1.0,
          heightFactor: 1.0,
          child: AnimatedContainer(
            duration: Motion.fast,
            // §4: ≥44 px tap targets — keep the pill look, raise the height.
            constraints: const BoxConstraints(minHeight: 44),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
            decoration: BoxDecoration(
              color: on ? AppColors.brand : Colors.white,
              borderRadius: BorderRadius.circular(AppRadius.pill),
              border: Border.all(
                color: on
                    ? AppColors.brand
                    : (_hover ? AppColors.brandLine : AppColors.line),
                width: 1.5,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.icon.isNotEmpty) ...[
                  Text(widget.icon, style: const TextStyle(fontSize: 13.5)),
                  const SizedBox(width: 8),
                ],
                Text(widget.label,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: on
                          ? Colors.white
                          : (_hover ? AppColors.brand : AppColors.inkSoft),
                    )),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Horizontal wrap of craving chips (`.chip-row`).
class CravingChipRow extends StatelessWidget {
  const CravingChipRow({
    super.key,
    required this.categories,
    required this.selectedId,
    required this.onSelect,
  });

  final List<({int? id, String name, String icon})> categories;
  final int? selectedId;
  final void Function(int? id) onSelect;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        CravingChip(
          label: "All cravings",
          icon: "🔥",
          selected: selectedId == null,
          onTap: () => onSelect(null),
        ),
        ...categories.map(
          (c) => CravingChip(
            label: c.name,
            icon: c.icon,
            selected: selectedId == c.id,
            onTap: () => onSelect(c.id),
          ),
        ),
      ],
    );
  }
}

/// Sidebar `.pill` count bubble.
class CountPill extends StatelessWidget {
  const CountPill({super.key, required this.count, this.onBrand = false});

  final int count;
  final bool onBrand;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      constraints: const BoxConstraints(minWidth: 22),
      decoration: BoxDecoration(
        color: onBrand ? Colors.white.withValues(alpha: .25) : AppColors.brand,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      alignment: Alignment.center,
      child: Text(
        "$count",
        style: GoogleFonts.plusJakartaSans(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          color: onBrand ? Colors.white : Colors.white,
        ),
      ),
    );
  }
}
