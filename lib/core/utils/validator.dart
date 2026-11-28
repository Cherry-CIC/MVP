String? validatePassword(String? value) {
  final password = value?.trim() ?? '';

  if (password.isEmpty) {
    return "Password cannot be empty";
  }
  if (password.length < 6) {
    return "Password must be at least 6 characters";
  }
  return null;
}

String? validateEmail(String? value) {
  final email = value?.trim() ?? '';

  if (email.isEmpty) {
    return "Email cannot be empty";
  }
  if (!RegExp(r"^[a-zA-Z0-9+_.-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]+$").hasMatch(email)) {
    return "Please enter a valid email";
  }
  return null;
}

String? validateUsername(String? value) {
  final username = value?.trim() ?? '';

  if (username.isEmpty) {
    return 'Username is required.';
  }
  final issues = <String>[];
  if (username.length < 3) issues.add('Use at least 3 characters.');
  if (username.length > 20) issues.add('Use at most 20 characters.');

  if (RegExp(r'\s').hasMatch(username)) {
    issues.add('Remove spaces or replace them with underscores.');
  }
  final punctuation = RegExp(r'[^A-Za-z0-9_\s]').allMatches(username);
  final symbols = <String>{};
  var hasOtherCharacters = false;
  for (final match in punctuation) {
    final character = match.group(0)!;
    if (character.codeUnitAt(0) >= 33 && character.codeUnitAt(0) <= 126) {
      symbols.add('“$character”');
    } else {
      hasOtherCharacters = true;
    }
  }
  if (symbols.isNotEmpty) {
    issues.add('Remove or replace ${symbols.join(', ')}.');
  }
  if (hasOtherCharacters) {
    issues.add('Use only letters A to Z, numbers and underscores.');
  }
  return issues.isEmpty ? null : issues.join(' ');
}

String? validateFirstName(String? value) {
  final firstName = value?.trim() ?? '';

  if (firstName.isEmpty) {
    return "First name cannot be empty";
  }
  if (firstName.length < 2) {
    return "First name must be at least 2 characters";
  }
  if (!RegExp(r"^[a-zA-Z\s]+$").hasMatch(firstName)) {
    return "First name can only contain letters and spaces";
  }
  return null;
}

String? validatePhoneNumber(String? value) {
  final phoneNumber = value?.trim() ?? '';

  if (phoneNumber.isEmpty) {
    return "Phone number cannot be empty";
  }
  final regExp = RegExp(r"^(?:\+44|0)\d{9,10}$");
  if (!regExp.hasMatch(phoneNumber)) {
    return "Please enter a valid UK phone number";
  }
  return null;
}

String? validateConfirmPassword(String? value, String? password) {
  final confirmPassword = value ?? '';
  final originalPassword = password ?? '';

  if (confirmPassword.isEmpty) {
    return "Confirm your password";
  }
  if (confirmPassword != originalPassword) {
    return "Passwords do not match";
  }
  return null;
}

// Listing titles and descriptions are free text, including numbers and punctuation.
String? validateDonationFormFields(String? value) {
  final field = value?.trim() ?? '';

  if (field.isEmpty) {
    return "This cannot be empty";
  }
  if (field.length < 2) {
    return "This must be at least 2 characters";
  }
  return null;
}

String? validateOptionalDonationFormFields(String? value) {
  final field = value?.trim() ?? '';

  if (field.isEmpty) {
    return null;
  }
  if (field.length < 2) {
    return "This must be at least 2 characters";
  }
  if (!RegExp(r"^[a-zA-Z\s]+$").hasMatch(field)) {
    return "This can only contain letters and spaces";
  }
  return null;
}
