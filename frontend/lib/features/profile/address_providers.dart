/// Saved delivery addresses (profile + checkout "deliver to" switching).
library;

import "package:flutter_riverpod/flutter_riverpod.dart";

import "../../core/models/models.dart";
import "../../core/network/api_client.dart";
import "../../core/network/api_endpoints.dart";
import "../auth/auth_controller.dart";

/// Public delivery-area lookup — every Cabadbaran City barangay the app
/// delivers to (name, fee, deliverable flag). Used by the address + register
/// dropdowns so nobody can save an address outside the city.
final barangaysProvider =
    FutureProvider.autoDispose<List<BarangayModel>>((ref) async {
  final data = await ApiClient.instance.get(ApiEndpoints.barangays);
  return [
    for (final e in data["items"] as List? ?? const [])
      BarangayModel.fromMap((e as Map).cast<String, dynamic>()),
  ];
});

class AddressesNotifier extends AsyncNotifier<List<AddressModel>> {
  @override
  Future<List<AddressModel>> build() async {
    final user = ref.watch(currentUserProvider);
    if (user == null) return const [];
    return _fetch();
  }

  Future<List<AddressModel>> _fetch() async {
    final data = await ApiClient.instance.get(ApiEndpoints.addresses);
    return (data["items"] as List)
        .whereType<Map>()
        .map((e) => AddressModel.fromMap(e.cast<String, dynamic>()))
        .toList();
  }

  Future<void> add(Map<String, dynamic> payload) async {
    await ApiClient.instance.post(ApiEndpoints.addresses, body: payload);
    state = AsyncValue.data(await _fetch());
  }

  Future<void> edit(int id, Map<String, dynamic> payload) async {
    await ApiClient.instance.patch(ApiEndpoints.address(id), body: payload);
    state = AsyncValue.data(await _fetch());
  }

  Future<void> setDefault(int id) async {
    await ApiClient.instance.patch(ApiEndpoints.addressDefault(id));
    state = AsyncValue.data(await _fetch());
  }

  Future<void> remove(int id) async {
    await ApiClient.instance.delete(ApiEndpoints.address(id));
    state = AsyncValue.data(await _fetch());
  }
}

final addressesProvider =
    AsyncNotifierProvider<AddressesNotifier, List<AddressModel>>(
        AddressesNotifier.new);

AddressModel? defaultAddressOf(List<AddressModel> list) {
  for (final a in list) {
    if (a.isDefault) return a;
  }
  return list.isEmpty ? null : list.first;
}

