/// Form validators — match the server rules (they are the same rules, so
/// the browser and the API always agree):
///  - id number: xxxx-xxxx                                  (§4.4)
///  - names: letters only, Title Case, 2-24 characters      (§4.5)
///  - birthdate: at least 18                                (§4.6)
///  - address: purok/street, barangay, city, province,
///    country, ZIP code                                      (§4.7)
///  - email format, username 6-20 characters                (§4.8, §4.9)
///  - password: 8-64 characters with an uppercase letter, a lowercase
///    letter, a number and a special character, plus a Weak / Medium /
///    Strong meter and a live requirement checklist      (§4.9)
///  - PH mobile: 09XXXXXXXXX / +639XXXXXXXXX                (§4.2)
/// One password rule and whether the current value already satisfies it.
/// The UI renders this list as a live checklist; the validator uses the
/// same list, so the checklist and the error message can never disagree.
class PasswordRule {
  const PasswordRule(this.label, this.met);

  final String label;
  final bool met;
}

class Validators {
  static final _emailRe = RegExp(r"^[^@\s]+@[^@\s]+\.[^@\s]+$");
  static final _phoneRe = RegExp(r"^(?:09\d{9}|\+639\d{9})$");
  static final _hasNumber = RegExp(r"\d");
  static final _hasUpper = RegExp(r"[A-Z]");
  static final _hasLower = RegExp(r"[a-z]");
  // A space is allowed in a password but never counts as the required
  // special character (mirrors PASSWORD_SPECIAL_RE on the server).
  static final _hasSpecial = RegExp(r"[^A-Za-z0-9\s]");
  static final _lettersRe = RegExp("[A-Za-zÀ-ž]");
  static final _idNumberRe = RegExp(r"^\d{4}-\d{4}$");
  static final _usernameRe = RegExp(r"^[A-Za-z][A-Za-z0-9]*$");
  static final _zipRe = RegExp(r"^\d{4}$");
  static final _threeSame = RegExp(r"(.)\1\1");

  // Seeded limits (student number 241-00864 -> D1 = 6, D2 = 4).
  static const int minUsernameLength = 6; // 6 + (D1 mod 3)
  static const int maxUsernameLength = 20; // 16 + (D2 mod 5)
  static const int minPasswordLength = 8; // 8 + (D2 mod 4)
  static const int maxPasswordLength = 64;
  static const int maxNameLength = 24; // 20 + D2
  static const int minNameLength = 2;
  static const int minAge = 18;

  // ---- sign up / login ------------------------------------------------
  static String? fullName(String? v) {
    final value = v?.trim() ?? "";
    if (value.isEmpty) return "Please enter your full name.";
    if (value.length < 2 || !value.contains(_lettersRe)) {
      return "Enter at least 2 letters.";
    }
    return null;
  }

  static String? idNumber(String? v) {
    final value = (v ?? "").trim();
    if (value.isEmpty) return "ID Number is required.";
    if (!_idNumberRe.hasMatch(value)) {
      return "ID Number must follow the format xxxx-xxxx.";
    }
    return null;
  }

  /// One name field (handout §4.5).
  static String? namePart(String? v, String label) {
    final value = (v ?? "").trim();
    if (value.isEmpty) return "$label is required.";
    if (value.length > maxNameLength) {
      return "$label must be at most $maxNameLength characters.";
    }
    if (value.length < minNameLength) {
      return "$label must be at least $minNameLength characters.";
    }
    if (RegExp(r"\d").hasMatch(value)) {
      return "Numbers are not allowed in $label.";
    }
    if (!RegExp(r"^[A-Za-z ]+$").hasMatch(value)) {
      return "Special characters are not allowed in $label.";
    }
    if (value.contains("  ")) {
      return "Double space is not allowed in $label.";
    }
    if (value == value.toUpperCase()) {
      return "Do not use all capital letters in $label.";
    }
    if (value != _titleCase(value)) {
      return "First letter of your ${label.toLowerCase()} must be capital.";
    }
    if (_threeSame.hasMatch(value)) {
      return "Three consecutive identical letters are not allowed in $label.";
    }
    return null;
  }

  static String _titleCase(String value) => value.split(" ").map((word) {
        if (word.isEmpty) return word;
        return word[0].toUpperCase() + word.substring(1).toLowerCase();
      }).join(" ");

  static String? birthdate(String? v) {
    final value = (v ?? "").trim();
    if (value.isEmpty) return "Birthdate is required.";
    final parsed = DateTime.tryParse(value);
    if (parsed == null) return "Birthdate must be a valid date.";
    if (parsed.isAfter(DateTime.now())) {
      return "Birthdate cannot be in the future.";
    }
    var age = DateTime.now().year - parsed.year;
    final hadBirthday = DateTime.now().month > parsed.month ||
        (DateTime.now().month == parsed.month &&
            DateTime.now().day >= parsed.day);
    if (!hadBirthday) age -= 1;
    if (age < minAge) {
      return "You must be at least $minAge years old to register.";
    }
    return null;
  }

  /// Age from a birthdate - the server recalculates it, never the browser.
  static int ageFromBirthdate(String v) {
    final parsed = DateTime.tryParse(v.trim());
    if (parsed == null) return 0;
    var age = DateTime.now().year - parsed.year;
    final hadBirthday = DateTime.now().month > parsed.month ||
        (DateTime.now().month == parsed.month &&
            DateTime.now().day >= parsed.day);
    if (!hadBirthday) age -= 1;
    return age;
  }

  static String? email(String? v) {
    final value = (v ?? "").trim();
    if (value.isEmpty) return "Email is required.";
    if (!_emailRe.hasMatch(value)) return "Enter a valid email address.";
    if (value.length > 100) return "Email must be at most 100 characters.";
    return null;
  }

  static String? username(String? v) {
    final value = (v ?? "").trim();
    if (value.isEmpty) return "Username is required.";
    if (value.length < minUsernameLength || value.length > maxUsernameLength) {
      return "Username must be $minUsernameLength to $maxUsernameLength characters.";
    }
    if (!_usernameRe.hasMatch(value)) {
      return "Username may contain letters and digits only, and must start with a letter.";
    }
    return null;
  }

  /// The shared password policy as a checklist.
  ///
  /// Registration, password reset and in-app changes all render this same
  /// list and validate against it, so the rules cannot drift between
  /// screens or between the client and the server.
  static List<PasswordRule> passwordRules(String? v) {
    final value = v ?? "";
    return [
      PasswordRule(
        "At least $minPasswordLength characters",
        value.length >= minPasswordLength && value.length <= maxPasswordLength,
      ),
      PasswordRule("An uppercase letter (A-Z)", _hasUpper.hasMatch(value)),
      PasswordRule("A lowercase letter (a-z)", _hasLower.hasMatch(value)),
      PasswordRule("A number (0-9)", _hasNumber.hasMatch(value)),
      PasswordRule("A special character (e.g. ! @ # \$ % & *)",
          _hasSpecial.hasMatch(value)),
    ];
  }

  static String? password(String? v) {
    final value = v ?? "";
    if (value.isEmpty) return "Password is required.";
    if (value.length > maxPasswordLength) {
      return "Use at most $maxPasswordLength characters.";
    }
    if (value.length < minPasswordLength) {
      return "Use at least $minPasswordLength characters.";
    }

    final unmet = passwordRules(value).where((rule) => !rule.met).toList();
    if (unmet.isEmpty) return null;

    final labels = unmet.map((rule) => _lowerFirst(rule.label)).toList();
    return "Password must include ${_joinWithAnd(labels)}.";
  }

  static String _lowerFirst(String text) =>
      text.isEmpty ? text : text[0].toLowerCase() + text.substring(1);

  static String _joinWithAnd(List<String> parts) {
    if (parts.isEmpty) return "";
    if (parts.length == 1) return parts.first;
    if (parts.length == 2) return "${parts[0]} and ${parts[1]}";
    return "${parts.sublist(0, parts.length - 1).join(", ")}, and ${parts.last}";
  }

  /// Weak / Medium / Strong, using the same rules as the policy.
  static String passwordStrength(String? v) {
    final value = v ?? "";
    if (passwordRules(value).any((rule) => !rule.met)) return "Weak";
    if (value.length < 10) return "Medium";
    return "Strong";
  }

  /// Reset / change password: the new password must rate Strong, not just
  /// "not Weak" like registration. The shared rules already require every
  /// character class, so the only extra gate is the 10-character length.
  static String? strongPassword(String? v) {
    final base = password(v);
    if (base != null) return base;
    if (passwordStrength(v) != "Strong") {
      return "Use at least 10 characters to make your password Strong.";
    }
    return null;
  }

  static String? confirmPassword(String? v, String original) {
    if ((v ?? "").isEmpty) return "Confirm your password.";
    if (v != original) return "Passwords do not match.";
    return null;
  }

  static String? phone(String? v, {bool required = false}) {
    final value = (v ?? "").replaceAll(RegExp(r"[\s\-()]"), "");
    if (value.isEmpty) return required ? "Phone number is required." : null;
    if (!_phoneRe.hasMatch(value)) {
      return "Use the format 0917 123 4567 or +63 917 123 4567";
    }
    return null;
  }

  /// Purok / Street: letters, digits and spaces, 3-50 characters.
  static String? street(String? v) {
    final value = (v ?? "").trim();
    if (value.isEmpty) return "Purok / Street is required.";
    if (!RegExp(r"^[A-Za-z0-9 ]+$").hasMatch(value)) {
      return "Purok / Street may contain letters, digits and spaces only.";
    }
    if (value.contains("  ")) {
      return "Double space is not allowed in Purok / Street.";
    }
    if (value.length < 3 || value.length > 50) {
      return "Purok / Street must be 3 to 50 characters.";
    }
    return null;
  }

  /// Barangay / City / Province / Country: Title Case, 2-50 characters.
  static String? titleCasePart(String? v, String label,
      {bool allowDigits = false}) {
    final value = (v ?? "").trim();
    if (value.isEmpty) return "$label is required.";
    final pattern = allowDigits ? r"^[A-Za-z0-9 ]+$" : r"^[A-Za-z ]+$";
    if (!RegExp(pattern).hasMatch(value)) {
      return "$label may contain letters and spaces only.";
    }
    if (value.contains("  ")) {
      return "Double space is not allowed in $label.";
    }
    if (value.length < 2 || value.length > 50) {
      return "$label must be 2 to 50 characters.";
    }
    if (value != _titleCase(value)) {
      return "$label must be in Title Case.";
    }
    return null;
  }

  /// Barangay: letters, digits, spaces and place-name symbols.
  /// Real Cabadbaran barangays include "Bay-ang" (hyphen) and "Poblacion 2".
  static String? barangay(String? v) {
    final value = (v ?? "").trim();
    if (value.isEmpty) return "Barangay is required.";
    if (!RegExp(r"^[A-Za-z0-9 '\-.,&/()]+$").hasMatch(value)) {
      return "Barangay may contain letters, digits, spaces and symbols.";
    }
    if (value.contains("  ")) return "Double space is not allowed in Barangay.";
    if (value.length < 2 || value.length > 50) {
      return "Barangay must be 2 to 50 characters.";
    }
    return null;
  }

  static String? zip(String? v) {
    final value = (v ?? "").trim();
    if (value.isEmpty) return "ZIP Code is required.";
    if (!_zipRe.hasMatch(value)) {
      return "ZIP Code must be exactly 4 digits.";
    }
    return null;
  }

  static String? allergies(String? v) {
    final value = (v ?? "").trim();
    if (value.isEmpty) return null;
    if (value.length > 100) {
      return "Allergies may contain at most 100 characters.";
    }
    if (!RegExp(r"^[A-Za-z, ]+$").hasMatch(value)) {
      return "Allergies may contain letters, commas and spaces only.";
    }
    return null;
  }

  static String? landmark(String? v) {
    final value = (v ?? "").trim();
    if (value.isEmpty) return null;
    if (value.length < 3 || value.length > 100) {
      return "Delivery Landmark must be 3 to 100 characters.";
    }
    if (!RegExp(r"^[A-Za-z0-9 '\-]+$").hasMatch(value)) {
      return "Delivery Landmark may contain letters, digits, spaces and hyphens only.";
    }
    return null;
  }

  static String? securityAnswer(String? v) {
    final value = (v ?? "").trim();
    if (value.isEmpty) return "Your Answer is required.";
    if (value.length < 2 || value.length > 50) {
      return "Your Answer must be 2 to 50 characters.";
    }
    if (!RegExp(r"^[A-Za-z ]+$").hasMatch(value)) {
      return "Your Answer may contain letters and spaces only.";
    }
    if (value.contains("  ")) {
      return "Double space is not allowed in Your Answer.";
    }
    return null;
  }

  static String? notEmpty(String? v, String label, {int min = 1}) {
    final value = (v ?? "").trim();
    if (value.length < min) return "$label is required.";
    return null;
  }

  static String? menuPrice(String? v) {
    final value = (v ?? "").trim();
    if (value.isEmpty) return "Price is required.";
    final price = double.tryParse(value.replaceFirst("₱", ""));
    if (price == null || price < 0) return "Enter a valid amount.";
    return null;
  }

  static String? promoCode(String? v) => notEmpty(v, "Promo code", min: 2);
}
