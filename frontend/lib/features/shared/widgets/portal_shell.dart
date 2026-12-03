/// The staff-portal chrome: a dark rail, a breadcrumb top bar and the
/// stat cards.
///
/// The restaurant and rider portals share this look (see `cabago-ui/`):
/// a near-black rail on the left with the portal name, and a light header
/// with a breadcrumb, a search field and the signed-in identity.
library;

import "package:flutter/material.dart";
import "package:google_fonts/google_fonts.dart";

import "../../../core/theme/app_colors.dart";
import "../../../core/theme/app_tokens.dart";
import "../../../core/theme/motion_prefs.dart";
import "motion.dart";

/// One entry in a [PortalSidebar].
class PortalNavItem {
  const PortalNavItem({
    required this.key,
    required this.label,
    required this.icon,
    this.badge,
  });

  final String key;
  final String label;
  final IconData icon;

  /// A small count on the right (open orders, pickups waiting, …).
  final String? badge;
}

/// The dark rail on the left of a staff portal.
class PortalSidebar extends StatelessWidget {
  const PortalSidebar({
    super.key,
    required this.portalLabel,
    required this.dotColor,
    required this.items,
    required this.current,
    required this.onSelect,
    this.bottom,
    this.identityName,
    this.identitySub,
    this.identityInitial,
    this.identityColor = AppColors.brand,
    this.width = 240,
  });

  /// "RIDER PORTAL" / "RESTAURANT PORTAL".
  final String portalLabel;

  /// The little coloured dot beside the portal name.
  final Color dotColor;

  final List<PortalNavItem> items;
  final String current;
  final ValueChanged<String> onSelect;

  /// An optional card above the identity (the online toggle, the opening
  /// hours, …).
  final Widget? bottom;

  final String? identityName;
  final String? identitySub;
  final String? identityInitial;
  final Color identityColor;

  final double width;

  @override
  Widget build(BuildContext context) {
    final selected = items.indexWhere((item) => item.key == current);
    return Container(
      width: width,
      color: AppColors.dark,
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _PortalBrand(),
          const SizedBox(height: 26),
          Row(
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: dotColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  portalLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.1,
                    color: AppColors.darkText.withValues(alpha: .78),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (items.isNotEmpty)
            SlidingNavHighlight(
              itemCount: items.length,
              currentIndex: selected < 0 ? 0 : selected,
              itemExtent: 43,
              highlightHeight: 39,
              color: Colors.white.withValues(alpha: .09),
              border: BorderSide(color: AppColors.brand, width: 1.4),
              itemBuilder: (context, index) {
                final item = items[index];
                return _PortalNavTile(
                  item: item,
                  selected: item.key == current,
                  onTap: () => onSelect(item.key),
                );
              },
            ),
          const Spacer(),
          if (bottom != null) ...[
            bottom!,
            const SizedBox(height: 14),
            Divider(color: Colors.white.withValues(alpha: .09), height: 1),
            const SizedBox(height: 14),
          ],
          _PortalIdentity(
            name: identityName,
            sub: identitySub,
            initial: identityInitial,
            color: identityColor,
          ),
        ],
      ),
    );
  }
}

class _PortalBrand extends StatelessWidget {
  const _PortalBrand();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 34,
          height: 34,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Colors.black.withValues(alpha: .08)),
          ),
          child: Image.asset(
            "assets/images/cabago_logo.png",
            fit: BoxFit.cover,
            filterQuality: FilterQuality.high,
            excludeFromSemantics: true,
          ),
        ),
        const SizedBox(width: 10),
        const Text(
          "CabaGo",
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: Colors.white,
            letterSpacing: -0.02,
          ),
        ),
      ],
    );
  }
}

class _PortalNavTile extends StatelessWidget {
  const _PortalNavTile({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final PortalNavItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final duration =
        MotionPrefs.gate(context) ? Duration.zero : Motion.navSlide;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.field),
          child: TweenAnimationBuilder<double>(
            // The shared panel behind the rows slides between sections; the
            // row only animates its icon/label colour, weight and tiny lift.
            tween:
                Tween<double>(begin: selected ? 1 : 0, end: selected ? 1 : 0),
            duration: duration,
            curve: Motion.smooth,
            builder: (context, t, _) {
              final iconColor =
                  Color.lerp(AppColors.darkText, AppColors.brand, t)!;
              final labelColor =
                  Color.lerp(AppColors.darkText, Colors.white, t)!;
              return Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                child: Row(
                  children: [
                    Transform.scale(
                      scale: 1 + .06 * t,
                      child: Icon(item.icon, size: 17, color: iconColor),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        item.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.lerp(
                                FontWeight.w600, FontWeight.w800, t),
                            color: labelColor),
                      ),
                    ),
                    if (item.badge != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.brand,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(item.badge!,
                            style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                color: Colors.white)),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _PortalIdentity extends StatelessWidget {
  const _PortalIdentity({
    required this.name,
    required this.sub,
    required this.initial,
    required this.color,
  });

  final String? name;
  final String? sub;
  final String? initial;
  final Color color;

  @override
  Widget build(BuildContext context) {
    if (name == null || name!.isEmpty) return const SizedBox.shrink();
    return Row(
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          alignment: Alignment.center,
          child: Text(
            initial ?? name!.characters.first.toUpperCase(),
            style: const TextStyle(
                fontSize: 13, fontWeight: FontWeight.w800, color: Colors.white),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(name!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: Colors.white)),
              if (sub != null)
                Text(sub!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 11,
                        color: AppColors.darkText.withValues(alpha: .62))),
            ],
          ),
        ),
      ],
    );
  }
}

/// The light header of a staff portal: breadcrumb, search and identity.
class PortalTopBar extends StatelessWidget {
  const PortalTopBar({
    super.key,
    required this.portal,
    required this.current,
    required this.searchHint,
    required this.searchController,
    required this.onSearch,
    this.onClearSearch,
    this.searching = false,
    this.identityName,
    this.identityInitial,
    this.identityColor = AppColors.brand,
    this.trailing,
    this.onLogout,
  });

  /// "Rider portal" / "Restaurant portal".
  final String portal;

  /// The page name after the breadcrumb arrow.
  final String current;

  final String searchHint;
  final TextEditingController searchController;
  final ValueChanged<String> onSearch;
  final VoidCallback? onClearSearch;
  final bool searching;

  final String? identityName;
  final String? identityInitial;
  final Color identityColor;

  /// An optional action on the right (Refresh).
  final Widget? trailing;

  /// Ends the session. When given, the identity becomes a dropdown whose
  /// only item is "Sign out" - the same pattern as the admin console.
  final VoidCallback? onLogout;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 68,
      padding: const EdgeInsets.symmetric(horizontal: 28),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: AppColors.line)),
      ),
      child: LayoutBuilder(builder: (context, box) {
        final w = box.maxWidth;
        // Narrow headers drop the breadcrumb and the name instead of
        // squeezing them to a few pixels.
        final showBreadcrumb = w > 700;
        final showName = w > 560;
        // Exactly ONE child flexes (the search box). A Row that divides
        // the leftover space between several Flexible children can round
        // itself into a half-pixel overflow; this one cannot.
        return Row(
          children: [
            if (showBreadcrumb) ...[
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: w * 0.34),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(portal,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 13.5, color: AppColors.muted)),
                    ),
                    const SizedBox(width: 8),
                    const Icon(Icons.chevron_right_rounded,
                        size: 16, color: AppColors.muted),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(current,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 13.5, fontWeight: FontWeight.w800)),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
            ],
            if (trailing != null) ...[trailing!, const SizedBox(width: 14)],
            Expanded(
              child: Align(
                alignment: Alignment.centerRight,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Container(
                    height: 52,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    decoration: BoxDecoration(
                      // Reference pill: soft cream fill, fully rounded, no
                      // border, magnifier on the left, generous padding.
                      color: AppColors.creamDeep,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.search_rounded,
                            size: 20, color: AppColors.muted),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: searchController,
                            textInputAction: TextInputAction.search,
                            onSubmitted: (v) => onSearch(v.trim()),
                            style: const TextStyle(fontSize: 15),
                            decoration: InputDecoration(
                              hintText: searchHint,
                              hintStyle: const TextStyle(
                                  fontSize: 15, color: AppColors.placeholder),
                              // The theme gives inputs a rounded outline and
                              // its enabled/focused states override a plain
                              // "border"; clear every state so only the pill
                              // shows.
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              disabledBorder: InputBorder.none,
                              // Do not paint the theme's white input fill -
                              // the pill behind already provides the surface.
                              filled: false,
                              isDense: true,
                            ),
                          ),
                        ),
                        if (searching)
                          const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        else if (onClearSearch != null &&
                            searchController.text.isNotEmpty)
                          GestureDetector(
                            onTap: onClearSearch,
                            child: const Icon(Icons.close_rounded,
                                size: 15, color: AppColors.muted),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 14),
            if (identityName != null)
              onLogout == null
                  // Owner portal: a plain identity chip.
                  ? _identity(
                      name: identityName!,
                      color: identityColor,
                      showName: showName,
                      maxWidth: w * 0.18,
                    )
                  // Rider portal: the chip is a dropdown that signs out,
                  // exactly like the admin console's account menu.
                  : PopupMenuButton<String>(
                      tooltip: "Account",
                      onSelected: (v) {
                        if (v == "logout") onLogout!();
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(
                            value: "logout",
                            child: Text("Sign out",
                                style: TextStyle(fontWeight: FontWeight.w700))),
                      ],
                      child: _identity(
                        name: identityName!,
                        color: identityColor,
                        showName: showName,
                        maxWidth: w * 0.18,
                      ),
                    ),
          ],
        );
      }),
    );
  }

  /// The signed-in identity chip: avatar, optional name, and - when the
  /// header owns a log-out - a chevron hinting that the chip opens a menu.
  Widget _identity({
    required String name,
    required Color color,
    required bool showName,
    required double maxWidth,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          alignment: Alignment.center,
          child: Text(
            identityInitial ?? name.characters.first.toUpperCase(),
            style: const TextStyle(
                fontSize: 13, fontWeight: FontWeight.w800, color: Colors.white),
          ),
        ),
        if (showName) ...[
          const SizedBox(width: 10),
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: Text(name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 13.5, fontWeight: FontWeight.w700)),
          ),
        ],
        if (onLogout != null) ...[
          const SizedBox(width: 4),
          const Icon(Icons.keyboard_arrow_down_rounded,
              size: 16, color: AppColors.muted),
        ],
      ],
    );
  }
}

/// A stat card: an icon chip, a number, a label and a muted sub-line.
class PortalStatCard extends StatelessWidget {
  const PortalStatCard({
    super.key,
    required this.icon,
    required this.value,
    required this.label,
    this.sub,
    this.iconColor = AppColors.brandSoft,
    this.iconForeground = AppColors.brand,
    this.action,
    this.onAction,
  });

  final IconData icon;
  final String value;
  final String label;

  /// The muted line under the label ("All time", "Plate AGN-4321").
  final String? sub;

  final Color iconColor;
  final Color iconForeground;

  /// A small link under the card ("Edit").
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: iconColor,
              borderRadius: BorderRadius.circular(10),
            ),
            alignment: Alignment.center,
            child: Icon(icon, size: 17, color: iconForeground),
          ),
          const SizedBox(height: 12),
          Text(value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  fontSize: 21, fontWeight: FontWeight.w800, height: 1.1)),
          const SizedBox(height: 4),
          Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style:
                  const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
          if (sub != null)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(sub!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style:
                      const TextStyle(fontSize: 11.5, color: AppColors.muted)),
            ),
          if (action != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: GestureDetector(
                onTap: onAction,
                child: Text(action!,
                    style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.brand)),
              ),
            ),
        ],
      ),
    );
  }
}

/// A pill tab with an optional count ("Pending · 2").
class PortalTabPills extends StatelessWidget {
  const PortalTabPills({
    super.key,
    required this.tabs,
    required this.current,
    required this.onSelect,
  });

  /// (key, label, count)
  final List<(String, String, int?)> tabs;
  final String current;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final duration =
        MotionPrefs.gate(context) ? Duration.zero : Motion.navSlide;
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (final (key, label, count) in tabs)
          PressScale(
            onTap: () => onSelect(key),
            selected: key == current,
            child: AnimatedContainer(
              duration: duration,
              curve: Motion.smooth,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
              decoration: BoxDecoration(
                color: key == current ? AppColors.brand : Colors.white,
                borderRadius: BorderRadius.circular(AppRadius.pill),
                border: Border.all(
                  color: key == current ? AppColors.brand : AppColors.line,
                ),
              ),
              child: AnimatedDefaultTextStyle(
                duration: duration,
                curve: Motion.smooth,
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: key == current ? Colors.white : AppColors.inkSoft),
                child: Text(
                  count == null || count == 0 ? label : "$label · $count",
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// The orange eyebrow above a page headline ("ORDERS", "PICKUP BOARD").
class PortalEyebrow extends StatelessWidget {
  const PortalEyebrow(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: GoogleFonts.plusJakartaSans(
        fontSize: 11,
        fontWeight: FontWeight.w800,
        letterSpacing: 1.1,
        color: AppColors.brand,
      ),
    );
  }
}
