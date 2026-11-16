import "package:flutter_test/flutter_test.dart";

import "package:cabago_app/core/utils/idempotency.dart";

/// The random bound of an idempotency key has to survive the Dart *web*
/// runtime.
///
/// On the web a shift count is masked to 5 bits, so `1 << 32` collapses and
/// `Random.nextInt` is handed 0 - it throws a RangeError before the
/// request is sent, and the customer can never place an order from a
/// browser. The bound is now a named constant so this cannot come back.
void main() {
  test("the random bound stays inside the safe range", () {
    expect(kIdempotencyRandomBound, greaterThan(0));
    expect(kIdempotencyRandomBound, lessThanOrEqualTo(0x7FFFFFFF));
    // A shift count of 32 or more is what JS masks - keep well clear.
    expect(kIdempotencyRandomBound, lessThan(1 << 30 + 1));
  });

  test("a key is unique, prefixed and non-empty", () {
    final a = newIdempotencyKey();
    final b = newIdempotencyKey();
    expect(a, startsWith("checkout-"));
    expect(a, isNotEmpty);
    expect(a, isNot(b));
  });

  test("the prefix names the operation", () {
    expect(newIdempotencyKey("reorder"), startsWith("reorder-"));
  });
}
