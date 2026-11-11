/// The dashboard top bar: deliver-to | search | bell | avatar.
///
/// Shared by the customer tabs so every screen in the portal carries the
/// same chrome (the mock shows it on Discover *and* My orders).
library;

import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:google_fonts/google_fonts.dart";

import "../../../core/theme/app_colors.dart";
import "../../../core/theme/app_tokens.dart";
import "../../auth/auth_controller.dart";
import "../../profile/address_providers.dart";
import "../notifications.dart";

class DashTopBar extends ConsumerWidget {
  const DashTopBar({
    super.key,
    required this.searchController,
    required this.onSearch,
    this.searchHint = "Search dishes, restaurants, or a craving",
    this.onClearSearch,
    this.showClearButton = false,
  });

  final TextEditingController searchController;
  final ValueChanged<String> onSearch;
  final String searchHint;
  final VoidCallback? onClearSearch;
  final bool showClearButton;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final home = ref.watch(addressesProvider);
    final address = home.valueOrNull == null
        ? null
        : defaultAddressOf(home.valueOrNull!);

    return Row(
      children: [
        Icon(Icons.location_on_rounded, size: 18, color: AppColors.brand),
        const SizedBox(width: 8),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 200),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text("DELIVER TO",
                  style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: .1,
                      color: AppColors.muted)),
              Row(
                children: [
                  Flexible(
                    child: Text(
                      "Home · ${address?.oneLine ?? "no address yet"}",
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                  ),
                  const Icon(Icons.keyboard_arrow_down_rounded,
                      size: 15, color: AppColors.muted),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: 14),
        // ---- search pill ------------------------------------------------
        Expanded(
          child: Container(
            height: 42,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(AppRadius.pill),
              border: Border.all(color: AppColors.line),
            ),
            child: Row(
              children: [
                const Icon(Icons.search_rounded, size: 17, color: AppColors.muted),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: searchController,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (v) => onSearch(v.trim()),
                    style: const TextStyle(fontSize: 13.5),
                    decoration: InputDecoration(
                      hintText: searchHint,
                      border: InputBorder.none,
                      isDense: true,
                    ),
                  ),
                ),
                if (showClearButton && onClearSearch != null)
                  GestureDetector(
                    onTap: onClearSearch,
                    child: const Icon(Icons.close_rounded,
                        size: 15, color: AppColors.muted),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 10),
        // §6.2 bell — real now (the old stub had no action/badge);
        // poll:false because the bottom-nav bell already polls.
        const NotificationsBell(poll: false),
        const SizedBox(width: 10),
        Container(
          width: 34,
          height: 34,
          decoration: const BoxDecoration(
              color: AppColors.brand, shape: BoxShape.circle),
          alignment: Alignment.center,
          child: Text(
            user != null && user.fullName.isNotEmpty
                ? user.fullName[0].toUpperCase()
                : "?",
            style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: Colors.white),
          ),
        ),
      ],
    );
  }
}

/// Small hint row under a search field, matching the mock's muted caption.
class SearchCaption extends StatelessWidget {
  const SearchCaption({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Text(
          text,
          style: GoogleFonts.plusJakartaSans(
              fontSize: 12.5, color: AppColors.muted, height: 1.5),
        ),
      );
}
