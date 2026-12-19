import 'dart:convert';

class Validators {
  Validators._();

  static String? requiredField(String? value, {String label = 'This field'}) {
    if (value == null || value.trim().isEmpty) {
      return '$label is required';
    }
    return null;
  }

  static String? displayName(
    String? value, {
    required String label,
    int maxLength = 60,
  }) {
    final error = requiredField(value, label: label);
    if (error != null) return error;
    final name = value!.trim();
    if (name.runes.length < 2 || name.runes.length > maxLength) {
      return '$label must be 2–$maxLength characters.';
    }
    if (name.contains(RegExp(r'[\x00-\x1F\x7F]'))) {
      return '$label must be on one line.';
    }
    return null;
  }

  static String? upiId(String? value) {
    final address = value?.trim() ?? '';
    if (address.isEmpty) return 'Enter your receiving UPI ID.';
    if (address.length > 100 ||
        !RegExp(r'^[a-zA-Z0-9._-]+@[a-zA-Z0-9._-]+$').hasMatch(address)) {
      return 'Enter a UPI ID such as name@bank.';
    }
    return null;
  }

  static String? mobileNumber(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Mobile number is required';
    }
    final cleaned = value.trim();
    if (!RegExp(r'^\+?[0-9]{10,13}$').hasMatch(cleaned)) {
      return 'Enter 10 to 13 digits, with an optional +.';
    }
    return null;
  }

  /// Strict validation for login & registration mobile numbers.
  /// Accepts valid 10-digit Indian numbers (starting with 6–9), +91 numbers,
  /// or valid international E.164 numbers (+ followed by 8–15 digits).
  static String? strictMobileNumber(String? value) {
    final raw = value?.trim() ?? '';
    if (raw.isEmpty) {
      return 'Enter your mobile number.';
    }
    if (!RegExp(r'^\+?[0-9]+$').hasMatch(raw)) {
      return 'Use only digits and an optional leading +.';
    }
    if (raw.startsWith('+')) {
      if (raw.startsWith('+91')) {
        final local = raw.substring(3);
        if (local.length != 10) {
          return 'Enter 10 digits after +91.';
        }
        if (!RegExp(r'^[6-9][0-9]{9}$').hasMatch(local) ||
            RegExp(r'^(\d)\1{9}$').hasMatch(local)) {
          return 'Enter a valid Indian mobile number.';
        }
        return null;
      }
      if (!RegExp(r'^\+[1-9][0-9]{7,14}$').hasMatch(raw)) {
        return 'Enter a valid international number with country code.';
      }
      return null;
    }
    if (raw.length < 10) {
      return 'Enter all 10 digits of your mobile number.';
    }
    if (raw.length > 10) {
      return 'Mobile number must be 10 digits (or start with +).';
    }
    if (!RegExp(r'^[6-9][0-9]{9}$').hasMatch(raw) ||
        RegExp(r'^(\d)\1{9}$').hasMatch(raw)) {
      return 'Enter a valid mobile number starting with 6–9.';
    }
    return null;
  }

  static String? accountPassword(String? value) {
    if (value == null || value.isEmpty) return 'Enter your password.';
    final bytes = utf8.encode(value).length;
    return bytes >= 8 && bytes <= 72
        ? null
        : 'Use a password between 8 and 72 bytes.';
  }

  static String? password(String? value) {
    if (value == null || value.isEmpty) {
      return 'Password is required';
    }
    if (value.length < 6 || value.length > 20) {
      return 'Password must be 6–20 characters';
    }
    return null;
  }

  /// The member registration endpoint accepts passwords from 6 to 10
  /// characters. Keep this separate from login validation so existing users
  /// with an older, longer password can still sign in.
  static String? registrationPassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Password is required';
    }
    if (value.length < 6 || value.length > 10) {
      return 'Password must be 6-10 characters';
    }
    return null;
  }
}
