import "package:cabago_app/core/utils/validators.dart";
import "package:flutter_test/flutter_test.dart";

/// The client-side mirror of the server policy. These tests keep the
/// checklist, the validator and the Weak / Medium / Strong meter aligned.
void main() {
  test("the policy requires upper, lower, number, special and 8+ chars", () {
    expect(Validators.password("GoodPass1!"), isNull);
    expect(Validators.password("goodpass1!"), contains("uppercase"));
    expect(Validators.password("GOODPASS1!"), contains("lowercase"));
    expect(Validators.password("GoodPass!!"), contains("number"));
    expect(Validators.password("GoodPass1"), contains("special"));
    expect(Validators.password("Aa1!"), contains("at least 8"));
  });

  test("each checklist rule is evaluated independently", () {
    final rules = Validators.passwordRules("Ab1!");
    expect(rules.map((rule) => rule.label).toList(), [
      "At least 8 characters",
      "An uppercase letter (A-Z)",
      "A lowercase letter (a-z)",
      "A number (0-9)",
      "A special character (e.g. ! @ # \$ % & *)",
    ]);
    expect(rules[0].met, isFalse); // too short
    expect(rules[1].met, isTrue); // A
    expect(rules[2].met, isTrue); // b
    expect(rules[3].met, isTrue); // 1
    expect(rules[4].met, isTrue); // !
  });

  test("strength is weak until every rule passes", () {
    expect(Validators.passwordStrength("GoodPass1"), "Weak");
    expect(Validators.passwordStrength("Aa1!aaaa"), "Medium");
    expect(Validators.passwordStrength("GoodPass1!"), "Strong");
  });

  test("a password change must be Strong, not just valid", () {
    // Medium: every rule passes, only the 10-character bar is short.
    expect(Validators.password("Aa1!aaaa"), isNull);
    expect(Validators.strongPassword("Aa1!aaaa"),
        contains("at least 10 characters"));
    // Strong passes, and the plain policy errors still win when rules fail.
    expect(Validators.strongPassword("GoodPass1!"), isNull);
    expect(Validators.strongPassword("short"), contains("at least 8"));
  });
}
