/// Order status stepper — the customer tracker rail + timeline rows.
library;

import "package:flutter/material.dart";
import "package:google_fonts/google_fonts.dart";

import "../../../core/models/models.dart";
import "../../../core/theme/app_colors.dart";
import "../../../core/theme/app_tokens.dart";
import "../../../core/theme/motion_prefs.dart";
import "../../../core/utils/formatters.dart";
import "../../../core/utils/order_status.dart";

/// Horizontal 5-dot rail across the top of the tracking screen.
class OrderStepper extends StatelessWidget {
  const OrderStepper({super.key, required this.status});

  final OrderStatus status; // current order status

  @override
  Widget build(BuildContext context) {
    final current = status;
    final currentBarIndex = switch (current) {
      OrderStatus.pending => 0,
      OrderStatus.accepted => 1,
      OrderStatus.preparing => 2,
      OrderStatus.readyForPickup => 2,
      OrderStatus.outForDelivery => 3,
      OrderStatus.delivered => 4,
      OrderStatus.cancelled => -1,
    };

    final labels = ["Placed", "Accepted", "Preparing", "On the way", "Delivered"];
    final icons = [
      Icons.receipt_long_rounded,
      Icons.verified_rounded,
      Icons.soup_kitchen_rounded,
      Icons.moped_rounded,
      Icons.task_alt_rounded,
    ];

    if (current == OrderStatus.cancelled) {
      return _CancelledBanner();
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.brandLine),
      ),
      child: Row(
        children: List.generate(labels.length * 2 - 1, (index) {
          // Even = node, odd = connector.
          if (index.isOdd) {
            final connectorProgress = index / 2 < currentBarIndex;
            return Expanded(
              child: Container(
                height: 3,
                margin: const EdgeInsets.only(top: 0),
                decoration: BoxDecoration(
                  color: connectorProgress
                      ? AppColors.brand
                      : AppColors.line,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            );
          }
          final node = index ~/ 2;
          final done = node <= currentBarIndex;
          final active = node == currentBarIndex;
          return SizedBox(
            width: 56,
            child: Column(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  width: active ? 34 : 28,
                  height: active ? 34 : 28,
                  decoration: BoxDecoration(
                    color: done ? AppColors.brand : AppColors.creamDeep,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: done ? AppColors.brand : AppColors.line,
                      width: 1.5,
                    ),
                  ),
                  child: Icon(
                    icons[node],
                    size: active ? 17 : 14,
                    color: done ? Colors.white : AppColors.muted,
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: 64,
                  child: Text(
                    labels[node],
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: done ? AppColors.ink : AppColors.muted,
                    ),
                  ),
                ),
              ],
            ),
          );
        }),
      ),
    );
  }
}

class _CancelledBanner extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.dangerBg,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.errorLine),
      ),
      child: const Row(
        children: [
          Icon(Icons.cancel_rounded, color: AppColors.statusCancelled, size: 22),
          SizedBox(width: 12),
          Text("This order was cancelled.",
              style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.statusCancelled)),
        ],
      ),
    );
  }
}

/// Vertical `.timeline` rows of OrderStatusHistory entries.
class OrderTimeline extends StatelessWidget {
  const OrderTimeline({super.key, required this.entries});

  final List<TimelineEntry> entries;

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 12),
        child: Text("Updates will appear here when the kitchen moves your order.",
            style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < entries.length; i++)
          _Row(
            entry: entries[i],
            isFirst: i == 0,
            isLast: i == entries.length - 1,
          ),
      ],
    );
  }
}

class _Row extends StatefulWidget {
  const _Row({required this.entry, required this.isFirst, required this.isLast});

  final TimelineEntry entry;
  final bool isFirst;
  final bool isLast;

  @override
  State<_Row> createState() => _RowState();
}

class _RowState extends State<_Row> {
  // §3b: the dot "fills" — soft tint first frame, then animates to the
  // status color once mounted (slow token; instant under Reduce motion).
  bool _filled = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _filled = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final meta = OrderStatus.from(widget.entry.status);
    final gate = MotionPrefs.gate(context);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            children: [
              if (!widget.isFirst)
                Expanded(
                  child: CustomPaint(
                    size: const Size(1, 24),
                    painter: _TimelineLinePainter(fill: true),
                  ),
                ),
              AnimatedContainer(
                // slow token = tracker progress language (§3b table).
                duration: gate ? Duration.zero : Motion.slow,
                curve: Motion.slowCurve,
                width: 26,
                height: 26,
                margin: const EdgeInsets.symmetric(vertical: 2),
                decoration: BoxDecoration(
                  color: _filled
                      ? meta.pillColor.withValues(alpha: .16)
                      : AppColors.creamDeep,
                  shape: BoxShape.circle,
                ),
                child: AnimatedSwitcher(
                  duration: gate ? Duration.zero : Motion.slow,
                  child: Icon(
                    meta.icon,
                    key: ValueKey("${meta.label}-$_filled"),
                    size: 14,
                    // Unfilled = outline in soft ink; filled = status color.
                    color: _filled ? meta.pillColor : AppColors.muted,
                  ),
                ),
              ),
              if (!widget.isLast)
                Expanded(
                  child: CustomPaint(
                    size: const Size(1, 24),
                    painter: _TimelineLinePainter(fill: true),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(meta.label,
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 13.5, fontWeight: FontWeight.w800)),
                  if (widget.entry.note != null &&
                      widget.entry.note!.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(widget.entry.note!,
                        style: const TextStyle(
                            fontSize: 12.5, color: AppColors.inkSoft)),
                  ],
                  const SizedBox(height: 2),
                  Text(formatDateTime(widget.entry.createdAt),
                      style: const TextStyle(
                          fontSize: 11.5, color: AppColors.muted)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TimelineLinePainter extends CustomPainter {
  const _TimelineLinePainter({required this.fill});

  final bool fill;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..strokeWidth = 2
      ..color = fill ? AppColors.brandLine : AppColors.line;
    canvas.drawLine(Offset(size.width / 2, 0), Offset(size.width / 2, size.height), paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
