/// Profile (old account bits): user details, saved addresses CRUD with a
/// barangay picker, favorites row, settings rows, log out.
library;

import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:go_router/go_router.dart";
import "package:google_fonts/google_fonts.dart";

import "../../../core/models/models.dart";
import "../../../core/network/api_client.dart";
import "../../../core/network/api_endpoints.dart";
import "../../../core/theme/app_colors.dart";
import "../../../core/theme/app_tokens.dart";
import "../../../core/theme/motion_prefs.dart";
import "../../../core/utils/formatters.dart";
import "../../../core/utils/validators.dart";
import "../../../features/auth/auth_controller.dart";
import "../../../features/discover/catalog_providers.dart"
    show favoritesProvider;
import "../../../features/profile/address_providers.dart";
import "../../shared/widgets/cabago_button.dart";
import "../../shared/widgets/cards.dart";
import "../../shared/widgets/layout.dart";
import "../../shared/widgets/state_views.dart";

/// Full favorite-restaurant cards straight from the API.
final favoriteRestaurantsProvider =
    FutureProvider.autoDispose<List<Restaurant>>((ref) async {
  final data = await ApiClient.instance.get(ApiEndpoints.favorites());
  return [
    for (final e in data["items"] as List? ?? const [])
      Restaurant.fromMap((e as Map).cast<String, dynamic>()),
  ];
});

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);

    return DashShell(
      current: "profile",
      userName: user?.fullName,
      userRole: user == null ? null : "Very good taste.",
      onLogout: () async => ref.read(authControllerProvider.notifier).logout(),
      basket: null,
      children: {
        "discover": DashEntry(Icons.explore_rounded, "Discover",
            (context) => const SizedBox.shrink()),
        "orders": DashEntry(Icons.inventory_2_outlined, "My orders",
            (context) => const SizedBox.shrink()),
        "profile": DashEntry(Icons.favorite_border_rounded,
            "Favorites & profile", (context) => const _ProfileBody()),
      },
      onNavigate: (key) {
        switch (key) {
          case "discover":
            context.go("/dashboard");
          case "orders":
            context.go("/dashboard/orders");
        }
      },
    );
  }
}

class _ProfileBody extends ConsumerStatefulWidget {
  const _ProfileBody();

  @override
  ConsumerState<_ProfileBody> createState() => _ProfileBodyState();
}

class _ProfileBodyState extends ConsumerState<_ProfileBody> {
  late final TextEditingController _name;
  late final TextEditingController _phone;
  bool _saving = false;
  String? _profileMsg;
  bool _profileErr = false;

  @override
  void initState() {
    super.initState();
    final user = ref.read(currentUserProvider);
    _name = TextEditingController(text: user?.fullName ?? "");
    _phone = TextEditingController(text: user?.phone ?? "");
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _saveProfile() async {
    final nameError = Validators.fullName(_name.text);
    if (nameError != null) {
      setState(() {
        _profileErr = true;
        _profileMsg = nameError;
      });
      return;
    }
    setState(() {
      _saving = true;
      _profileMsg = null;
    });
    try {
      await ApiClient.instance.patch(ApiEndpoints.myProfile, body: {
        "full_name": _name.text.trim(),
        if (_phone.text.trim().isNotEmpty)
          "phone": _phone.text.trim(),
      });
      await ref.read(authControllerProvider.notifier).refreshUser();
      setState(() {
        _profileErr = false;
        _profileMsg = "Profile saved. Looking sharp.";
      });
    } catch (e) {
      setState(() {
        _profileErr = true;
        _profileMsg = e is ApiException ? e.message : "$e";
      });
    }
    if (mounted) setState(() => _saving = false);
  }

  Future<void> _addOrEditAddress([AddressModel? existing]) async {
    final saved = await showCabagoSheet<Map<String, dynamic>?>(
      context,
      _AddressFormSheet(existing: existing),
    );
    if (saved == null) return;
    try {
      final notifier = ref.read(addressesProvider.notifier);
      if (existing == null) {
        await notifier.add(saved);
      } else {
        await notifier.edit(existing.id, saved);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(e is ApiException ? e.message : "$e",
            style: const TextStyle(fontSize: 13)),
        backgroundColor: AppColors.errorInk,
        behavior: SnackBarBehavior.floating,
      ));
    }
  }

  Future<void> _deleteAddress(AddressModel address) async {
    try {
      await ref.read(addressesProvider.notifier).remove(address.id);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(e is ApiException ? e.message : "$e",
            style: const TextStyle(fontSize: 13)),
        backgroundColor: AppColors.errorInk,
        behavior: SnackBarBehavior.floating,
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final addresses = ref.watch(addressesProvider);
    final favorites = ref.watch(favoriteRestaurantsProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text("Your account",
            style: const TextStyle(
                fontSize: 26, fontWeight: FontWeight.w800, letterSpacing: -0.02)),
        const SizedBox(height: 16),
        // ---- profile card -----------------------------------------
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(AppRadius.card),
            boxShadow: AppShadows.soft,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: const BoxDecoration(
                        color: AppColors.brand, shape: BoxShape.circle),
                    alignment: Alignment.center,
                    child: Text(
                      user != null && user.fullName.isNotEmpty
                          ? user.fullName[0].toUpperCase()
                          : "?",
                      style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: Colors.white),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(user?.fullName ?? "—",
                          style: const TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w800)),
                      Text(user?.email ?? "",
                          style: const TextStyle(
                              fontSize: 12.5, color: AppColors.muted)),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _LabeledField(label: "Full name", controller: _name),
              const SizedBox(height: 10),
              _LabeledField(label: "Phone number", controller: _phone),
              const SizedBox(height: 14),
              Row(
                children: [
                  if (_profileMsg != null)
                    Expanded(
                      child: Text(_profileMsg!,
                          style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: _profileErr
                                  ? AppColors.errorInk
                                  : AppColors.successInk)),
                    ),
                  CabagoButton(
                    label: _saving ? "Saving…" : "Save profile",
                    small: true,
                    onPressed: _saving ? null : _saveProfile,
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        // ---- accessibility (P4 §3b) --------------------------------
        const _ReduceMotionCard(),
        const SizedBox(height: 22),
        // ---- addresses ---------------------------------------------
        SectionHeader(
          title: "Delivery addresses",
          subtitle: "Used at checkout — charges the barangay's delivery fee",
          compact: true,
          actionLabel: "Add address",
          onAction: () => _addOrEditAddress(),
        ),
        addresses.when(
          loading: () => const Shimmer(child: ListRowsSkeleton(rows: 3, rowHeight: 56)),
          error: (e, _) => ErrorView(
            error: e,
            onRetry: () => ref.invalidate(addressesProvider),
          ),
          data: (list) {
            if (list.isEmpty) {
              return EmptyView(
                icon: Icons.map_outlined,
                title: "No addresses saved yet",
                message:
                    "Add one so checkout knows where the food is headed.",
                actionLabel: "Add address",
                onAction: () => _addOrEditAddress(),
                compact: true,
              );
            }
            return Column(
              children: [
                for (final address in list)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _AddressRow(
                      address: address,
                      onEdit: () => _addOrEditAddress(address),
                      onDelete: () => _deleteAddress(address),
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 22),
        // ---- favorites ----------------------------------------------
        SectionHeader(
          title: "Your favorites",
          subtitle: "Spots you hit the little heart for",
          compact: true,
        ),
        favorites.maybeWhen(
          data: (favList) {
            if (favList.isEmpty) {
              return EmptyView(
                icon: Icons.favorite_border_rounded,
                title: "No favorites yet",
                message: "Tap the heart on any spot to pin it here.",
                actionLabel: "Browse spots",
                onAction: () => context.go("/dashboard"),
                compact: true,
              );
            }
            return Column(
              children: [
                for (final r in favList)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius:
                            BorderRadius.circular(AppRadius.card),
                        boxShadow: AppShadows.soft,
                      ),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 52,
                            height: 52,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: FoodImage(url: r.imageUrl),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(r.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w800)),
                                Text(
                                    "${etaLabel(r.deliveryTimeMin, r.deliveryTimeMax)} · ${pesoCompact(r.deliveryFee)}",
                                    style: const TextStyle(
                                        fontSize: 12,
                                        color: AppColors.muted)),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          RoundIconButton(
                            icon: Icons.favorite_rounded,
                            highlight: AppColors.brand,
                            onTap: () {
                              ref
                                  .read(favoritesProvider.notifier)
                                  .toggle(r.id);
                              ref.invalidate(favoriteRestaurantsProvider);
                            },
                          ),
                          const SizedBox(width: 8),
                          CabagoButton(
                            label: "Order",
                            small: true,
                            onPressed: () =>
                                context.go("/dashboard/restaurant/${r.id}"),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
          orElse: () => const SizedBox.shrink(),
        ),
        const SizedBox(height: 26),
        Center(
          child: CabagoButton(
            label: "Log out",
            style: CabagoButtonStyle.dangerGhost,
            onPressed: () async {
              await ref.read(authControllerProvider.notifier).logout();
              if (context.mounted) context.go("/");
            },
          ),
        ),
        const SizedBox(height: 10),
      ],
    );
  }
}

class _LabeledField extends StatelessWidget {
  const _LabeledField({required this.label, required this.controller});

  final String label;
  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: GoogleFonts.plusJakartaSans(
                fontSize: 12.5, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          style: const TextStyle(fontSize: 13.5),
          decoration: const InputDecoration(isDense: true),
        ),
      ],
    );
  }
}

class _AddressRow extends StatelessWidget {
  const _AddressRow({
    required this.address,
    required this.onEdit,
    required this.onDelete,
  });

  final AddressModel address;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.card),
        boxShadow: AppShadows.soft,
      ),
      child: Row(
        children: [
          const Icon(Icons.location_on_rounded,
              size: 18, color: AppColors.brand),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(address.label,
                        style: const TextStyle(
                            fontSize: 13.5, fontWeight: FontWeight.w800)),
                    if (address.isDefault) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.brand,
                          borderRadius:
                              BorderRadius.circular(AppRadius.pill),
                        ),
                        child: const Text("DEFAULT",
                            style: TextStyle(
                                fontSize: 8.5,
                                fontWeight: FontWeight.w800,
                                color: Colors.white)),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 3),
                Text(address.oneLine,
                    maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 12, color: AppColors.inkSoft)),
              ],
            ),
          ),
          IconButton(
            onPressed: onEdit,
            iconSize: 17,
            icon: const Icon(Icons.edit_outlined, color: AppColors.muted),
          ),
          IconButton(
            onPressed: onDelete,
            iconSize: 17,
            icon: const Icon(Icons.delete_outline_rounded,
                color: AppColors.muted),
          ),
        ],
      ),
    );
  }
}

/// Add/edit address sheet with the barangay dropdown.
class _AddressFormSheet extends ConsumerStatefulWidget {
  const _AddressFormSheet({this.existing});

  final AddressModel? existing;

  @override
  ConsumerState<_AddressFormSheet> createState() => _AddressFormSheetState();
}

class _AddressFormSheetState extends ConsumerState<_AddressFormSheet> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _label;
  late final TextEditingController _street;
  late final TextEditingController _apt;
  late final TextEditingController _city;
  String? _barangay;
  bool _default = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final a = widget.existing;
    _label = TextEditingController(text: a?.label ?? "Home");
    _street = TextEditingController(text: a?.street ?? "");
    _apt = TextEditingController(text: a?.apt ?? "");
    _city = TextEditingController(text: a?.city ?? "Cabadbaran City");
    _barangay = a?.barangay;
    _default = a?.isDefault ?? false;
  }

  @override
  void dispose() {
    _label.dispose();
    _street.dispose();
    _apt.dispose();
    _city.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    Navigator.pop(context, {
      "label": _label.text.trim(),
      "street": _street.text.trim(),
      if (_apt.text.trim().isNotEmpty) "apt": _apt.text.trim(),
      "barangay": _barangay ?? "",
      "city": _city.text.trim(),
      "is_default": _default,
    });
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
      child: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                    color: AppColors.line,
                    borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 18),
            Text(widget.existing == null ? "Add address" : "Edit address",
                style: const TextStyle(
                    fontSize: 17, fontWeight: FontWeight.w800)),
            const SizedBox(height: 16),
            _SheetField(label: "Label", controller: _label, hint: "Home / Tita's place"),
            const SizedBox(height: 12),
            _SheetField(label: "Street", controller: _street, hint: "M.R. Palma St."),
            const SizedBox(height: 12),
            _SheetField(label: "Purok / lot (optional)", controller: _apt, hint: "Purok 2"),
            const SizedBox(height: 12),
            Text("Barangay",
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 12.5, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            // Dropdown comes straight from the DB lookup — only Cabadbaran
            // City barangays we actually deliver to can be picked.
            ref.watch(barangaysProvider).when(
              loading: () => const InlineLoading(height: 56),
              error: (e, _) => const Text(
                  "Barangay list unavailable — is the backend running?",
                  style: TextStyle(fontSize: 12.5, color: AppColors.errorInk)),
              data: (rows) {
                final open =
                    rows.where((b) => b.isDeliverable).toList()
                      ..sort((a, b) => a.name.compareTo(b.name));
                return DropdownButtonFormField<String>(
                  initialValue: _barangay,
                  isDense: true,
                  validator: (v) => (v == null || v.isEmpty)
                      ? "Pick a barangay — deliveries stay inside Cabadbaran City."
                      : null,
                  hint: const Text("Pick your barangay",
                      style: TextStyle(fontSize: 13.5)),
                  decoration: const InputDecoration(
                    isDense: true,
                    border: OutlineInputBorder(
                        borderRadius:
                            BorderRadius.all(Radius.circular(10))),
                  ),
                  items: [
                    for (final b in open)
                      DropdownMenuItem(
                          value: b.name,
                          child: Text(b.name,
                              style: const TextStyle(fontSize: 13.5))),
                  ],
                  onChanged: (v) => setState(() => _barangay = v),
                );
              },
            ),
            const SizedBox(height: 6),
            Text("CabaGo delivers inside Cabadbaran City only.",
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 11.5, color: AppColors.muted)),
            const SizedBox(height: 12),
            _SheetField(
                label: "City",
                controller: _city,
                hint: "Cabadbaran City",
                readOnly: true),
            const SizedBox(height: 12),
            CheckboxListTile(
              value: _default,
              onChanged: (v) => setState(() => _default = v ?? false),
              activeColor: AppColors.brand,
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: const Text("Make this my default address",
                  style: TextStyle(
                      fontSize: 13.5, fontWeight: FontWeight.w600)),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: CabagoButton(
                label: _busy ? "Saving…" : "Save address",
                onPressed: _busy ? null : _submit,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SheetField extends StatelessWidget {
  const _SheetField({
    required this.label,
    required this.controller,
    required this.hint,
    this.readOnly = false,
  });

  final String label;
  final TextEditingController controller;
  final String hint;
  final bool readOnly;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: GoogleFonts.plusJakartaSans(
                fontSize: 12.5, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          readOnly: readOnly,
          validator: (v) => v != null && v.trim().isEmpty
              ? "$label is required."
              : null,
          style: const TextStyle(fontSize: 13.5),
          decoration: InputDecoration(hintText: hint, isDense: true),
        ),
      ],
    );
  }
}

/// "Reduce motion" tile (P4 §3b accessibility switch). Toggling it
/// collapses page transitions, the skeleton shimmer and hover lifts
/// right away; the OS-level reduced-motion request also feeds the same
/// gate, so the switch shows what's actually in effect.
class _ReduceMotionCard extends StatelessWidget {
  const _ReduceMotionCard();

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: MotionPrefs.reduced,
      builder: (context, on, _) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(AppRadius.card),
          boxShadow: AppShadows.soft,
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: const BoxDecoration(
                color: AppColors.brandSoft,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.motion_photos_off_rounded,
                  size: 19, color: AppColors.brand),
            ),
            const SizedBox(width: 14),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text("Reduce motion",
                      style: TextStyle(
                          fontSize: 13.5, fontWeight: FontWeight.w800)),
                  SizedBox(height: 3),
                  Text(
                    "Calms screen movement — page transitions, shimmer "
                    "loaders and hover lifts stop animating.",
                    style: TextStyle(fontSize: 12, color: AppColors.muted),
                  ),
                ],
              ),
            ),
            Switch.adaptive(
              value: on,
              activeThumbColor: AppColors.brand,
              onChanged: (v) => MotionPrefs.setReduced(v),
            ),
          ],
        ),
      ),
    );
  }
}
