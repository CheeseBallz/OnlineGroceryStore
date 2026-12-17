/// Form validators shared by the auth, cart, checkout and support screens.
class Validators {
  Validators._();

  static final RegExp _emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
  static final RegExp _twoDecimalPattern = RegExp(r'^\d+(\.\d{1,2})?$');
  static final RegExp _digitPattern = RegExp(r'\d');
  static final RegExp _passwordSpecialPattern = RegExp(r'[!@#$%&]');

  static String? requiredText(
    String? value, {
    String message = 'This field is required.',
  }) {
    if (value == null || value.trim().isEmpty) {
      return message;
    }
    return null;
  }

  static String? name(String? value) {
    return requiredText(value, message: 'Name is required.');
  }

  static String? username(String? value) {
    return requiredText(value, message: 'Username is required.');
  }

  static String? phone(String? value) {
    final digits = (value ?? '').replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) {
      return 'Phone number is required.';
    }
    if (digits.length < 10 || digits.length > 15) {
      return 'Enter a valid phone number (10-15 digits).';
    }
    return null;
  }

  static String? cnic(String? value) {
    final digits = (value ?? '').replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) {
      return 'CNIC is required.';
    }
    if (digits.length != 13) {
      return 'CNIC must contain exactly 13 digits.';
    }
    return null;
  }

  static String? licenseNumber(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) {
      return 'Driving license number is required.';
    }
    if (text.length < 4) {
      return 'Enter a valid license number.';
    }
    return null;
  }

  static String? vehicleNumber(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) {
      return 'Vehicle number is required.';
    }
    if (text.length < 3) {
      return 'Enter a valid vehicle number.';
    }
    return null;
  }

  static String? email(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) {
      return 'Email is required.';
    }
    if (!_emailPattern.hasMatch(text)) {
      return 'Enter a valid email address.';
    }
    return null;
  }

  static String? password(String? value) {
    final text = value ?? '';
    if (text.isEmpty) {
      return 'Password is required.';
    }
    if (text.length < 6) {
      return 'Password must be at least 6 characters long.';
    }
    if (!_digitPattern.hasMatch(text)) {
      return 'Password must contain at least one digit.';
    }
    if (!_passwordSpecialPattern.hasMatch(text)) {
      return 'Password must contain one of ! @ # \$ % &.';
    }
    return null;
  }

  static String? cardNumber(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) {
      return 'Card number is required.';
    }
    if (!RegExp(r'^\d{16}$').hasMatch(text)) {
      return 'Card number must be exactly 16 digits.';
    }
    return null;
  }

  static String? cardPin(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) {
      return 'PIN is required.';
    }
    if (!RegExp(r'^\d{4}$').hasMatch(text)) {
      return 'PIN must be exactly 4 digits.';
    }
    return null;
  }

  static String? cvv(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) {
      return 'CVV is required.';
    }
    if (!RegExp(r'^\d{3}$').hasMatch(text)) {
      return 'CVV must be exactly 3 digits.';
    }
    return null;
  }

  static String? address(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) {
      return 'Address is required.';
    }
    if (text.length < 5) {
      return 'Address must be at least 5 characters.';
    }
    return null;
  }

  static String? quantity(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) {
      return 'Quantity is required.';
    }
    if (!_twoDecimalPattern.hasMatch(text)) {
      return 'Enter a quantity with up to 2 decimal places.';
    }
    final parsed = double.tryParse(text);
    if (parsed == null) {
      return 'Enter a valid quantity.';
    }
    if (parsed <= 0) {
      return 'Quantity must be greater than 0.';
    }
    if (parsed > 100) {
      return 'Quantity cannot be more than 100.';
    }
    return null;
  }

  static double? parseQuantity(String? value) {
    if (quantity(value) != null) {
      return null;
    }
    return double.parse(value!.trim());
  }

  static String? distance(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) {
      return 'Distance is required.';
    }
    final parsed = double.tryParse(text);
    if (parsed == null || !parsed.isFinite) {
      return 'Enter a valid distance in kilometres.';
    }
    if (parsed <= 0) {
      return 'Distance must be greater than 0 km.';
    }
    return null;
  }

  static String? complaint(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) {
      return 'Complaint or query cannot be empty.';
    }
    if (text.length > 100) {
      return 'Complaint or query cannot exceed 100 characters.';
    }
    return null;
  }

  static String? positiveDecimal(
    String? value, {
    String label = 'Value',
    bool allowZero = false,
  }) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) {
      return '$label is required.';
    }
    final parsed = double.tryParse(text);
    if (parsed == null || !parsed.isFinite) {
      return 'Enter a valid $label.';
    }
    if (allowZero ? parsed < 0 : parsed <= 0) {
      return allowZero
          ? '$label cannot be negative.'
          : '$label must be greater than 0.';
    }
    return null;
  }

  static double? parseDecimal(String? value) {
    if (value == null || value.trim().isEmpty) {
      return null;
    }
    final parsed = double.tryParse(value.trim());
    if (parsed == null || !parsed.isFinite) {
      return null;
    }
    return parsed;
  }
}
