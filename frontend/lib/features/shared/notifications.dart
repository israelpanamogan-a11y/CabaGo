/// §6.2 notifications bell — list state + unread-count polling + panel.
///
/// One StateNotifier shared by every portal shell. The bell itself runs
/// a light poller (15 s, paused while the browser tab is hidden) that
/// only hits `/notifications/unread-count`; the full list is (re)loaded
/// when the panel opens or after mark-read/unread toggles.
library;

import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:go_router/go_router.dart";
import "package:google_fonts/google_fonts.dart";

import "../../core/models/models.dart";
import "../../core/network/api_client.dart";
import "../../core/network/api_endpoints.dart";
import "../../core/theme/app_colors.dart";
import "../../core/theme/app_tokens.dart";
import "../../core/utils/formatters.dart";
import "../../core/utils/live_poller.dart";
import "widgets/cabago_button.dart";
import "widgets/state_views.dart";

class NotificationsState {
  const NotificationsState({
    this.items = const [],
    this.unread = 0,
    this.loading = false,
    this.loaded = false,
  });

  final List<NotificationModel> items;
  final int unread;
  final bool loading;
  final bool loaded;

  NotificationsState copyWith({
    List<NotificationModel>? items,
    int? unread,
    bool? loading,
    bool? loaded,
  }) =>
      NotificationsState(
        items: items ?? this.items,
        unread: unread ?? this.unread,
        loading: loading ?? this.loading,
        loaded: loaded ?? this.loaded,
      );
}

class NotificationsController extends StateNotifier<NotificationsState> {
  NotificationsController() : super(const NotificationsState());

  /// Full refresh: newest 50 items + the authoritative unread total.
  Future<void> refresh() async {
    state = state.copyWith(loading: true);
    try {
      final data = await ApiClient.instance.get(ApiEndpoints.notifications);
      final items = ((data["items"] ?? const []) as List)
          .whereType<Map>()
          .map((e) => NotificationModel.fromMap(e.cast<String, dynamic>()))
          .toList();
      state = state.copyWith(
        items: items,
        unread: (data["unread"] ?? 0) as int,
        loading: false,
        loaded: true,
      );
    } catch (e) {
      state = state.copyWith(loading: false, loaded: true);
      rethrow;
    }
  }

  /// Cheap poll (bell badge only — no list traffic).
  Future<void> refreshUnread() async {
    try {
      final data =
          await ApiClient.instance.get(ApiEndpoints.notificationsUnreadCount);
      state = state.copyWith(unread: (data["unread"] ?? 0) as int);
    } catch (_) {
      // Silent: a missed badge poll must never surface an error.
    }
  }

  Future<void> markRead(int id) async {
    try {
      await ApiClient.instance.post(ApiEndpoints.notificationRead(id));
      state = state.copyWith(
        items: [
          for (final n in state.items)
            if (n.id == id)
              NotificationModel(
                  id: n.id,
                  title: n.title,
                  body: n.body,
                  orderId: n.orderId,
                  isRead: true,
                  createdAt: n.createdAt)
            else
              n,
        ],
        unread: (state.unread - 1).clamp(0, state.unread),
      );
    } catch (_) {
      // Keep the optimistic UI; the next full refresh reconciles.
    }
  }

  Future<void> markAllRead() async {
    try {
      await ApiClient.instance.post(ApiEndpoints.notificationsReadAll);
      state = state.copyWith(
        items: [
          for (final n in state.items)
            NotificationModel(
                id: n.id,
                title: n.title,
                body: n.body,
                orderId: n.orderId,
                isRead: true,
                createdAt: n.createdAt),
        ],
        unread: 0,
      );
    } catch (_) {
      // Same optimistic policy as markRead.
    }
  }
}

final notificationsProvider =
    StateNotifierProvider<NotificationsController, NotificationsState>(
        (ref) => NotificationsController());

/// The bell icon-button (with unread badge) used by every topbar.
class NotificationsBell extends ConsumerStatefulWidget {
  const NotificationsBell({
    super.key,
    this.accent = AppColors.ink,
    this.poll = true,
  });

  /// Icon color that matches the portal's topbar (role accent).
  final Color accent;

  /// Whether THIS instance runs the 15 s unread poller. Keep exactly one
  /// polling bell per shell; duplicates (e.g. the discover header bell
  /// alongside the bottom-nav bell) pass false and just render state —
  /// every instance still fetches unread once on mount.
  final bool poll;

  @override
  ConsumerState<NotificationsBell> createState() => _NotificationsBellState();
}

class _NotificationsBellState extends ConsumerState<NotificationsBell> {
  LivePoller? _poller;

  @override
  void initState() {
    super.initState();
    if (widget.poll) {
      _poller = LivePoller(
        () => ref.read(notificationsProvider.notifier).refreshUnread(),
        interval: const Duration(seconds: 15),
      )..start();
    }
    // First badge read right after the first frame (never inside
    // initState itself — Riverpod container work must be deferred).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(notificationsProvider.notifier).refreshUnread();
    });
  }

  @override
  void dispose() {
    _poller?.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(notificationsProvider);
    final unread = state.unread > 0;
    return Semantics(
      button: true,
      label: "Notifications"
          "${unread ? ', ${state.unread} unread' : ''}",
      child: IconButton(
        tooltip: "Notifications",
        onPressed: () => showNotificationsPanel(context, ref),
        style: IconButton.styleFrom(
          shape: const CircleBorder(),
          backgroundColor: Colors.white,
          side: const BorderSide(color: AppColors.line, width: 1.5),
          minimumSize: const Size(44, 44),
        ),
        icon: Badge(
          isLabelVisible: unread,
          label: Text(state.unread > 99 ? "99+" : "${state.unread}",
              style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w800,
                  color: Colors.white)),
          backgroundColor: AppColors.errorInk,
          offset: const Offset(6, -4),
          child: Icon(Icons.notifications_none_rounded,
              size: 20, color: widget.accent),
        ),
      ),
    );
  }
}

/// Right-aligned overlay listing the 50 newest notifications.
Future<void> showNotificationsPanel(
    BuildContext context, WidgetRef ref) async {
  final notifier = ref.read(notificationsProvider.notifier);
  // Always re-pull the list when the panel opens so it's fresh.
  await notifier.refresh();

  if (!context.mounted) return;
  showDialog(
    context: context,
    barrierColor: Colors.black.withValues(alpha: .25),
    builder: (dialogContext) {
      return Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 420,
            maxHeight: MediaQuery.sizeOf(context).height * 0.8,
          ),
          child: Dialog(
            backgroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.card),
            ),
            child: Consumer(builder: (context, ref, _) {
              final state = ref.watch(notificationsProvider);
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // header
                  Container(
                    padding: const EdgeInsets.fromLTRB(18, 16, 12, 14),
                    decoration: const BoxDecoration(
                      border: Border(
                          bottom: BorderSide(color: AppColors.line)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.notifications_none_rounded,
                            size: 19, color: AppColors.brand),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Text("Notifications",
                              style: GoogleFonts.plusJakartaSans(
                                  fontSize: 14.5, fontWeight: FontWeight.w800)),
                        ),
                        if (state.unread > 0)
                          TextButton(
                            onPressed: () => ref
                                .read(notificationsProvider.notifier)
                                .markAllRead(),
                            child: Text("Mark all read",
                                style: GoogleFonts.plusJakartaSans(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.brand)),
                          ),
                        RoundIconButton(
                          icon: Icons.close_rounded,
                          size: 32,
                          onTap: () => Navigator.of(dialogContext).pop(),
                          label: "Close notifications",
                          highlight: AppColors.inkSoft,
                        ),
                      ],
                    ),
                  ),
                  // list
                  Flexible(
                    child: state.loading && state.items.isEmpty
                        ? const SizedBox(
                            height: 220,
                            child: Center(
                              child: CircularProgressIndicator(
                                  strokeWidth: 3, color: AppColors.brand),
                            ),
                          )
                        : state.items.isEmpty
                            ? const EmptyView(
                                icon: Icons.notifications_off_rounded,
                                title: "Nothing yet",
                                message:
                                    "Order updates will show up here as they happen.",
                                compact: true,
                              )
                            : ListView.builder(
                                shrinkWrap: true,
                                padding: const EdgeInsets.all(10),
                                itemCount: state.items.length,
                                itemBuilder: (context, i) {
                                  final n = state.items[i];
                                  return _NotificationRow(
                                      item: n,
                                      onOpen: () {
                                        Navigator.of(dialogContext).pop();
                                        // Viewing = read, order-linked or
                                        // not — otherwise the badge lingers.
                                        ref
                                            .read(notificationsProvider
                                                .notifier)
                                            .markRead(n.id);
                                        if (n.orderId != null &&
                                            n.orderId! > 0) {
                                          context.go(
                                              "/dashboard/orders/${n.orderId}");
                                        }
                                      });
                                },
                              ),
                  ),
                ],
              );
            }),
          ),
        ),
      );
    },
  );
}

class _NotificationRow extends StatelessWidget {
  const _NotificationRow({required this.item, required this.onOpen});

  final NotificationModel item;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onOpen,
      borderRadius: BorderRadius.circular(AppRadius.field),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // unread dot / read check
            Container(
              width: 30,
              height: 30,
              margin: const EdgeInsets.only(top: 2),
              decoration: BoxDecoration(
                color: item.isRead
                    ? AppColors.creamDeep
                    : AppColors.brandSoft,
                shape: BoxShape.circle,
              ),
              child: Icon(
                item.isRead
                    ? Icons.check_rounded
                    : Icons.notifications_active_rounded,
                size: 15,
                color:
                    item.isRead ? AppColors.muted : AppColors.brand,
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.title,
                      maxLines: 2, overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 13, fontWeight: FontWeight.w800)),
                  if (item.body != null && item.body!.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(item.body!,
                        maxLines: 2, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 12, color: AppColors.inkSoft)),
                  ],
                  const SizedBox(height: 2),
                  Text(formatDateTime(item.createdAt),
                      style: const TextStyle(
                          fontSize: 10.5, color: AppColors.muted)),
                ],
              ),
            ),
            if (!item.isRead) ...[
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                      color: AppColors.brand, shape: BoxShape.circle),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
