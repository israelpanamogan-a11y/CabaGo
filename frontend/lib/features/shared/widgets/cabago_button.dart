/// Buttons 1:1 with the CSS `.btn` family.
///
///  primary — orange pill with glow    (.btn.btn-primary)
///  ghost   — white, 1.5px line border (.btn.btn-ghost)
///  white   — solid white on colored bg (.btn.btn-white)
///  all support small (btn-sm) + full-width (btn-block)
library;

import "package:flutter/material.dart";
import "package:google_fonts/google_fonts.dart";

import "../../../core/theme/app_colors.dart";
import "../../../core/theme/app_tokens.dart";

enum CabagoButtonStyle { primary, ghost, white, dangerGhost }

class CabagoButton extends StatefulWidget {
  const CabagoButton({
    super.key,
    required this.label,
    this.onPressed,
    this.style = CabagoButtonStyle.primary,
    this.small = false,
    this.block = false,
    this.icon,
    this.trailing,
    this.padding,
  });

  final String label;
  final VoidCallback? onPressed;
  final CabagoButtonStyle style;
  final bool small;
  final bool block;
  final IconData? icon;
  final Widget? trailing;
  final EdgeInsetsGeometry? padding;

  @override
  State<CabagoButton> createState() => _CabagoButtonState();
}

class _CabagoButtonState extends State<CabagoButton> {
  bool _hover = false;
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final fontSize = widget.small ? 13.5 : 14.5;
    final horizontal = widget.small ? 18.0 : 26.0;

    Color bg;
    Color fg;
    BorderSide side = BorderSide.none;
    List<BoxShadow> shadows = const [];

    switch (widget.style) {
      case CabagoButtonStyle.primary:
        bg = _down ? AppColors.brandDark : AppColors.brand;
        if (_hover) bg = AppColors.brandDark;
        fg = Colors.white;
        shadows = AppShadows.primary;
      case CabagoButtonStyle.ghost:
        bg = _hover ? AppColors.brandSoft : Colors.white;
        fg = _hover ? AppColors.brand : AppColors.ink;
        side = const BorderSide(color: AppColors.line, width: 1.5);
      case CabagoButtonStyle.white:
        bg = Colors.white;
        fg = AppColors.ink;
      case CabagoButtonStyle.dangerGhost:
        bg = _hover ? AppColors.danger : AppColors.dangerBg;
        fg = _hover ? Colors.white : AppColors.danger;
        side = const BorderSide(color: Color(0xFFEFC3C3), width: 1.5);
    }

    final child = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (widget.icon != null) ...[
          Icon(widget.icon, size: widget.small ? 15 : 16.5, color: fg),
          const SizedBox(width: 8),
        ],
        Flexible(
          child: Text(widget.label,
              style: GoogleFonts.plusJakartaSans(
                fontSize: fontSize,
                fontWeight: FontWeight.w700,
                color: fg,
                letterSpacing: -0.01),
              overflow: TextOverflow.ellipsis),
        ),
        if (widget.trailing != null) ...[
          const SizedBox(width: 6),
          widget.trailing!,
        ],
      ],
    );

    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() {
        _hover = false;
        _down = false;
      }),
      child: GestureDetector(
        onTapDown: enabled ? (_) => setState(() => _down = true) : null,
        onTapCancel: enabled
            ? () => setState(() => _down = false)
            : null,
        onTap: widget.onPressed,
        child: AnimatedContainer(
          duration: Motion.fast,
          height: widget.small ? 36 : 46,
          padding: widget.padding ??
              EdgeInsets.symmetric(horizontal: horizontal, vertical: 0),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: enabled ? bg : AppColors.creamDeep,
            borderRadius: BorderRadius.circular(AppRadius.pill),
            border: side == BorderSide.none
                ? null
                : Border.fromBorderSide(side),
            boxShadow: enabled && widget.style == CabagoButtonStyle.primary
                ? shadows
                : null,
          ),
          child: enabled
              ? child
              : Text(widget.label,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: fontSize,
                    fontWeight: FontWeight.w700,
                    color: AppColors.muted,
                  )),
        ),
      ),
    );
  }
}

/// `.btn-block` variant that stretches.
class CabagoBlockButton extends StatelessWidget {
  const CabagoBlockButton({
    super.key,
    required this.label,
    this.onPressed,
    this.style = CabagoButtonStyle.primary,
    this.icon,
    this.small = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final CabagoButtonStyle style;
  final IconData? icon;
  final bool small;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: CabagoButton(
        label: label,
        onPressed: onPressed,
        style: style,
        icon: icon,
        small: small,
      ),
    );
  }
}

/// `.link-arrow` — bold orange text links.
class LinkArrow extends StatefulWidget {
  const LinkArrow({super.key, required this.label, this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  State<LinkArrow> createState() => _LinkArrowState();
}

class _LinkArrowState extends State<LinkArrow> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onPressed,
        child: Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: widget.label,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: _hover ? AppColors.brandDark : AppColors.brand,
                ),
              ),
              const TextSpan(
                  text: " →",
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.brand)),
            ],
          ),
        ),
      ),
    );
  }
}

/// `.icon-btn` round white icons (mode toggle, basket close, etc.).
class RoundIconButton extends StatelessWidget {
  const RoundIconButton({
    super.key,
    required this.icon,
    this.onTap,
    this.highlight,
    this.size = 44,
    this.label,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final Color? highlight;
  final double size;

  /// Screen-reader label (§4: semantic labels on icon buttons). Falls
  /// back to a sensible untitled-button warning if omitted — pass one.
  final String? label;

  @override
  Widget build(BuildContext context) {
    // 44px default (§4 44px minimum tap targets); smaller circles keep
    // their look but should sit inside a padded ≥44 hit area where used.
    Widget button = InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          border:
              Border.all(color: highlight ?? AppColors.line, width: 1.5),
        ),
        child: Icon(icon,
            size: 17, color: highlight ?? AppColors.inkSoft),
      ),
    );
    if (label != null) {
      button = Semantics(button: true, label: label, child: button);
    }
    return button;
  }
}
