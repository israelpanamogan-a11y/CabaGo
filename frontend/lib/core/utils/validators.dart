/// Form validators — match the server rules and the old HTML forms:
///  - email format
///  - password: at least 8 chars including a number  (register.html)
///  - PH mobile: 09XXXXXXXXX / +639XXXXXXXXX          (spec)
class Validators {
  static final _emailRe =
      RegExp(r"^[^@\s]+@[^@\s]+\.[^@\s]+$");
  static final _phoneRe =
      RegExp(r"^(?:09\d{9}|\+639\d{9})$");
  static final _hasNumber = RegExp(r"\d");
  static final _lettersRe = RegExp("[A-Za-zÀ-ž]");

  // ---- sign up / login ------------------------------------------------
  static String? fullName(String? v) {
    final value = v?.trim() ?? "";
    if (value.isEmpty) return "Please enter your full name.";
    if (value.length < 2 || !value.contains(_lettersRe)) {
      return "Enter at least 2 letters.";
    }
    return null;
  }

  static String? email(String? v) {
    final value = (v ?? "").trim();
    if (value.isEmpty) return "Email is required.";
    if (!_emailRe.hasMatch(value)) return "Enter a valid email address.";
    return null;
  }

  static String? password(String? v) {
    final value = v ?? "";
    if (value.isEmpty) return "Password is required.";
    if (value.length < 8) return "Use at least 8 characters.";
    if (!_hasNumber.hasMatch(value)) return "Include at least one number.";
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

  static String? promoCode(String? v) =>
      notEmpty(v, "Promo code", min: 2);
}
