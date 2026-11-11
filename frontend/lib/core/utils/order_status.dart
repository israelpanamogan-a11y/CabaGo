/// Order status metadata for the 6-step flow + role-based next actions.
///
/// Flow: pending → accepted → preparing → ready_for_pickup →
///       out_for_delivery → delivered   (+ cancelled side-channel)
library;

import "package:flutter/material.dart";

import "../theme/app_colors.dart";

enum OrderStatus {
  pending,
  accepted,
  preparing,
  readyForPickup,
  outForDelivery,
  delivered,
  cancelled;

  static OrderStatus from(String? raw) {
    switch (raw) {
      case "accepted":
        return OrderStatus.accepted;
      case "preparing":
        return OrderStatus.preparing;
      case "ready_for_pickup":
        return OrderStatus.readyForPickup;
      case "out_for_delivery":
        return OrderStatus.outForDelivery;
      case "delivered":
        return OrderStatus.delivered;
      case "cancelled":
        return OrderStatus.cancelled;
      default:
        return OrderStatus.pending;
    }
  }

  String get apiValue {
    switch (this) {
      case OrderStatus.pending:
        return "pending";
      case OrderStatus.accepted:
        return "accepted";
      case OrderStatus.preparing:
        return "preparing";
      case OrderStatus.readyForPickup:
        return "ready_for_pickup";
      case OrderStatus.outForDelivery:
        return "out_for_delivery";
      case OrderStatus.delivered:
        return "delivered";
      case OrderStatus.cancelled:
        return "cancelled";
    }
  }

  /// Human copy identical to the CSS order badges.
  String get label {
    switch (this) {
      case OrderStatus.pending:
        return "Pending";
      case OrderStatus.accepted:
        return "Accepted";
      case OrderStatus.preparing:
        return "Preparing";
      case OrderStatus.readyForPickup:
        return "Ready for pickup";
      case OrderStatus.outForDelivery:
        return "Out for delivery";
      case OrderStatus.delivered:
        return "Delivered";
      case OrderStatus.cancelled:
        return "Cancelled";
    }
  }

  /// Toastr-style badge colors lifted from style.css status selectors.
  Color get pillColor {
    switch (this) {
      case OrderStatus.pending:
        return AppColors.statusPending; // #f0c36c
      case OrderStatus.accepted:
        return AppColors.statusDelivered; // #1e874b (confirmed)
      case OrderStatus.preparing:
      case OrderStatus.readyForPickup:
        return AppColors.statusPreparing; // #e8a04c
      case OrderStatus.outForDelivery:
        return AppColors.brand;
      case OrderStatus.delivered:
        return AppColors.statusDelivered; // #1e874b
      case OrderStatus.cancelled:
        return AppColors.statusCancelled; // #b3423e
    }
  }

  IconData get icon {
    switch (this) {
      case OrderStatus.pending:
        return Icons.schedule_rounded;
      case OrderStatus.accepted:
        return Icons.verified_rounded;
      case OrderStatus.preparing:
        return Icons.soup_kitchen_rounded;
      case OrderStatus.readyForPickup:
        return Icons.takeout_dining_rounded;
      case OrderStatus.outForDelivery:
        return Icons.moped_rounded;
      case OrderStatus.delivered:
        return Icons.task_alt_rounded;
      case OrderStatus.cancelled:
        return Icons.cancel_rounded;
    }
  }
}

/// Ordered customer-facing tracker steps (cancelled breaks out of the rail).
const List<OrderStatus> kCustomerSteps = [
  OrderStatus.pending,
  OrderStatus.accepted,
  OrderStatus.preparing,
  OrderStatus.outForDelivery,
  OrderStatus.delivered,
];

/// Everything a screen needs to render the tracker + action buttons.
class OrderStatusMeta {
  const OrderStatusMeta._();

  /// Next legal transition per role (mirrors order_service TRANSITIONS).
  static OrderStatus? nextStatus(OrderStatus current, String role) {
    switch (current) {
      case OrderStatus.pending:
        return role == "customer" ? null : OrderStatus.accepted;
      case OrderStatus.accepted:
        return (role == "restaurant" || role == "admin")
            ? OrderStatus.preparing
            : null;
      case OrderStatus.preparing:
        return (role == "restaurant" || role == "admin")
            ? OrderStatus.readyForPickup
            : null;
      case OrderStatus.readyForPickup:
        return (role == "rider" || role == "admin")
            ? OrderStatus.outForDelivery
            : null;
      case OrderStatus.outForDelivery:
        return (role == "rider" || role == "admin")
            ? OrderStatus.delivered
            : null;
      case OrderStatus.delivered:
      case OrderStatus.cancelled:
        return null;
    }
  }

  /// Whether this role may cancel from the current state.
  static bool canCancel(OrderStatus current, String role) {
    switch (role) {
      case "customer":
        return current == OrderStatus.pending || current == OrderStatus.accepted;
      case "restaurant":
        return current.index <= OrderStatus.preparing.index &&
            current.index >= OrderStatus.pending.index;
      default: // admin
        return current.index < OrderStatus.outForDelivery.index &&
            current != OrderStatus.cancelled;
    }
  }

  /// Progress 0..1 for the tracker rail.
  static double progress(OrderStatus current) {
    switch (current) {
      case OrderStatus.pending:
        return 0 / 4;
      case OrderStatus.accepted:
        return 1 / 4;
      case OrderStatus.preparing:
        return 2 / 4;
      case OrderStatus.outForDelivery:
        return 3 / 4;
      case OrderStatus.delivered:
        return 1;
      case OrderStatus.readyForPickup:
        return 2 / 4; // same rail position for customers
      case OrderStatus.cancelled:
        return 0;
    }
  }
}
