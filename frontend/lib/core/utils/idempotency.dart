/// Idempotency keys for write requests that must not be duplicated.
///
/// A key is a prefix, a timestamp and a random suffix. The random bound
/// matters: on the Dart **web** runtime a shift count is masked to 5 bits,
/// so `1 << 32` collapses and `Random.nextInt` is handed 0 - it throws a
/// RangeError *before* the request is sent, and the customer can never
/// place an order from a browser. Keep the bound inside 2^31.
library;

import "dart:math";

/// The exclusive upper bound for the random part of a key.
///
/// 2^30 is comfortably inside `Random.nextInt`'s range on the VM and on
/// the web, and no shift is involved that a JS runtime could mask.
const int kIdempotencyRandomBound = 1 << 30;

/// Build a new idempotency key.
///
/// [prefix] names the operation ("checkout", "reorder", …) so a key that
/// shows up in a log is readable.
String newIdempotencyKey([String prefix = "checkout"]) {
  final random = Random.secure();
  final suffix = List.generate(
    4,
    (_) =>
        random.nextInt(kIdempotencyRandomBound).toRadixString(16).padLeft(8, "0"),
  ).join();
  return "$prefix-${DateTime.now().microsecondsSinceEpoch}-$suffix";
}
