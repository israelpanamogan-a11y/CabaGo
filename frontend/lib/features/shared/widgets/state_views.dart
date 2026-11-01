/// Loading, empty, and error states — used on EVERY data screen.
library;

import "package:flutter/material.dart";
import "package:google_fonts/google_fonts.dart";

import "../../../core/theme/app_colors.dart";
import "../../../core/theme/app_tokens.dart";
import "../../../core/theme/motion_prefs.dart";
import "../error_messages.dart";
import "cabago_button.dart";

/// Centered spinner with the CabaGo whistle.
class LoadingView extends StatelessWidget {
  const LoadingView({super.key, this.text = "Warming up the plates…"});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            width: 30,
            height: 30,
            child: CircularProgressIndicator(
                strokeWidth: 3, color: AppColors.brand),
          ),
          const SizedBox(height: 14),
          Text(text,
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 13, color: AppColors.muted)),
        ],
      ),
    );
  }
}

/// Inline (non-blocking) loading for card grids etc.
class InlineLoading extends StatelessWidget {
  const InlineLoading({super.key, this.height = 140});

  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: const Center(
        child: CircularProgressIndicator(strokeWidth: 3, color: AppColors.brand),
      ),
    );
  }
}

// =====================================================================
// Skeleton loaders (P4 §3b: shimmer instead of spinners for lists).
// Hand-rolled — a moving highlight sweeps the placeholder shapes; the
// Reduce motion switch / OS setting collapses the sweep to static blocks.
// =====================================================================

/// Sweeping highlight mask applied to placeholder shapes below it.
class Shimmer extends StatefulWidget {
  const Shimmer({super.key, required this.child});

  final Widget child;

  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _sweep = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );

  @override
  void initState() {
    super.initState();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Gate changes (user switch / OS setting) stop or resume the sweep.
    if (MotionPrefs.gate(context)) {
      _sweep.stop();
    } else if (!_sweep.isAnimating) {
      _sweep.repeat();
    }
  }

  @override
  void dispose() {
    _sweep.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Reduced motion: static blocks are enough information for a
    // "content is coming" layout — no moving highlight.
    if (MotionPrefs.gate(context)) {
      return widget.child;
    }
    return AnimatedBuilder(
      animation: _sweep,
      builder: (context, child) {
        // Highlight band slides left → right across the shapes.
        final x = -2.0 * _sweep.value;
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) => LinearGradient(
            begin: Alignment(x - 1, 0),
            end: Alignment(x + 1, 0),
            colors: const [Color(0xFFECE5DE), Color(0xFFFAF8F5), Color(0xFFECE5DE)],
            stops: const [0.2, 0.5, 0.8],
          ).createShader(bounds),
          child: child,
        );
      },
      child: widget.child,
    );
  }
}

/// One rounded placeholder block (line, avatar, photo…).
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({
    super.key,
    this.width,
    required this.height,
    this.radius = 8,
  });

  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: AppColors.line,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}

/// A text-line placeholder (width fraction of its container).
class SkeletonLine extends StatelessWidget {
  const SkeletonLine({super.key, this.fraction = 1, this.height = 12});

  final double fraction;
  final double height;

  @override
  Widget build(BuildContext context) {
    return FractionallySizedBox(
      widthFactor: fraction,
      alignment: Alignment.centerLeft,
      child: SkeletonBox(height: height, radius: 6),
    );
  }
}

/// Skeleton stand-in for the discover restaurant grid — mirrors
/// RestaurantCard's shape (photo, name, dashed meta rows).
class RestaurantGridSkeleton extends StatelessWidget {
  const RestaurantGridSkeleton({super.key, this.columns = 3, this.count = 6});

  final int columns;
  final int count;

  @override
  Widget build(BuildContext context) {
    return GridView.count(
      crossAxisCount: columns,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 16,
      crossAxisSpacing: 16,
      childAspectRatio: 0.72,
      children: [
        for (var i = 0; i < count; i++)
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(AppRadius.card),
              boxShadow: AppShadows.soft,
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.card),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: SizedBox.expand(child: SkeletonBox(height: double.infinity, radius: 4))),
                  const SizedBox(height: 10),
                  const SkeletonLine(fraction: .8, height: 13),
                  const SizedBox(height: 6),
                  const SkeletonLine(fraction: .55, height: 10),
                  const SizedBox(height: 6),
                  const SkeletonLine(fraction: .95, height: 10),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Generic row skeleton — orders list, portal boards, admin tables.
class ListRowsSkeleton extends StatelessWidget {
  const ListRowsSkeleton({super.key, this.rows = 4, this.rowHeight = 64});

  final int rows;
  final double rowHeight;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < rows; i++) ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(AppRadius.card),
              boxShadow: AppShadows.soft,
            ),
            child: Row(
              children: [
                const SkeletonBox(width: 34, height: 34, radius: 8),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SkeletonLine(fraction: .6, height: 11),
                      const SizedBox(height: 7),
                      const SkeletonLine(fraction: .4, height: 10),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                const SkeletonBox(width: 64, height: 22, radius: 999),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
      ],
    );
  }
}

/// Portal board / panel placeholder — matches the admin and owner cards.
class PanelSkeleton extends StatelessWidget {
  const PanelSkeleton({
    super.key,
    this.height = 200,
    this.tiles = 4,
  });

  final double height;
  final int tiles;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.card),
        boxShadow: AppShadows.soft,
      ),
      child: Shimmer(
        child: LayoutBuilder(builder: (context, box) {
          const gap = 12.0;
          final tileW = (box.maxWidth - gap * 3) / 4;
          return Row(
            children: [
              for (var i = 0; i < tiles.clamp(1, 4); i++) ...[
                if (i > 0) const SizedBox(width: gap),
                SkeletonBox(width: tileW, height: double.infinity, radius: 10),
              ],
            ],
          );
        }),
      ),
    );
  }
}

/// Featured-empty state with icon + call to action.
class EmptyView extends StatelessWidget {
  const EmptyView({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.actionLabel,
    this.onAction,
    this.compact = false,
  });

  final IconData icon;
  final String title;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
          horizontal: 24, vertical: compact ? 28 : 48),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.card),
        boxShadow: AppShadows.soft,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: const BoxDecoration(
              color: AppColors.brandSoft,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 26, color: AppColors.brand),
          ),
          const SizedBox(height: 14),
          Text(title,
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 15.5, fontWeight: FontWeight.w800)),
          if (message != null) ...[
            const SizedBox(height: 6),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 340),
              child: Text(message!,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 13,
                      color: AppColors.muted,
                      height: 1.5)),
            ),
          ],
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 16),
            CabagoButton(
              label: actionLabel!,
              small: true,
              onPressed: onAction,
            ),
          ],
        ],
      ),
    );
  }
}

/// Error card with retry. Messages come pre-translated from ApiException.
class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final display = friendlyMessage(error);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.errorBg,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.errorLine),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.wifi_off_rounded,
              size: 26, color: AppColors.errorInk),
          const SizedBox(height: 10),
          Text("Something went sideways",
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 15, fontWeight: FontWeight.w800,
                  color: AppColors.errorInk)),
          const SizedBox(height: 6),
          Text(display,
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 13, color: AppColors.inkSoft, height: 1.5)),
          const SizedBox(height: 14),
          CabagoButton(
            label: "Try again",
            small: true,
            style: CabagoButtonStyle.ghost,
            onPressed: onRetry,
          ),
        ],
      ),
    );
  }
}

/// Horizontal `.flash` banner (success / error variants from the CSS).
class FlashBanner extends StatelessWidget {
  const FlashBanner({
    super.key,
    required this.message,
    this.isError = false,
    this.onDismiss,
  });

  final String message;
  final bool isError;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: isError ? AppColors.errorBg : AppColors.successBg,
        borderRadius: BorderRadius.circular(AppRadius.field),
        border: Border.all(
            color: isError ? AppColors.errorLine : AppColors.successLine),
      ),
      child: Row(
        children: [
          Icon(
            isError ? Icons.error_outline_rounded : Icons.check_circle_rounded,
            size: 16,
            color: isError ? AppColors.errorInk : AppColors.successInk,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(message,
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: isError ? AppColors.errorInk : AppColors.successInk)),
          ),
          if (onDismiss != null)
            InkWell(
              onTap: onDismiss,
              child: Icon(Icons.close_rounded,
                  size: 13,
                  color: isError ? AppColors.errorInk : AppColors.successInk),
            ),
        ],
      ),
    );
  }
}

/// Sliver-free scroll refresher used by data screens.
class PullToRefresh extends StatelessWidget {
  const PullToRefresh({
    super.key,
    required this.onRefresh,
    required this.child,
    this.scrollController,
  });

  final Future<void> Function() onRefresh;
  final Widget child;
  final ScrollController? scrollController;

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRefresh,
      color: AppColors.brand,
      backgroundColor: Colors.white,
      child: child,
    );
  }
}
