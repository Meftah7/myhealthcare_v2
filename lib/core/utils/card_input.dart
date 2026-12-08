library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

enum CardBrand { visa, mastercard, amex, discover, unknown }

extension CardBrandX on CardBrand {
  String get label => switch (this) {
    CardBrand.visa => 'Visa',
    CardBrand.mastercard => 'Mastercard',
    CardBrand.amex => 'Amex',
    CardBrand.discover => 'Discover',
    CardBrand.unknown => 'Card',
  };

  List<int> get groups => switch (this) {
    CardBrand.amex => const [4, 6, 5],
    _ => const [4, 4, 4, 4, 3],
  };

  int get maxDigits => this == CardBrand.amex ? 15 : 19;

  int get cvcLength => this == CardBrand.amex ? 4 : 3;
}

CardBrand cardBrandOf(String input) {
  final d = input.replaceAll(RegExp(r'\D'), '');
  if (d.isEmpty) return CardBrand.unknown;
  if (d.startsWith('4')) return CardBrand.visa;
  if (RegExp(r'^(5[1-5]|22[2-9]|2[3-6]|27[01]|2720)').hasMatch(d)) {
    return CardBrand.mastercard;
  }
  if (RegExp(r'^3[47]').hasMatch(d)) return CardBrand.amex;
  if (RegExp(r'^(6011|65|64[4-9]|622)').hasMatch(d)) return CardBrand.discover;
  return CardBrand.unknown;
}

bool luhnValid(String input) {
  final d = input.replaceAll(RegExp(r'\D'), '');
  if (d.length < 12) return false;
  var sum = 0;
  var alt = false;
  for (var i = d.length - 1; i >= 0; i--) {
    var n = d.codeUnitAt(i) - 48;
    if (n < 0 || n > 9) return false;
    if (alt) {
      n *= 2;
      if (n > 9) n -= 9;
    }
    sum += n;
    alt = !alt;
  }
  return sum % 10 == 0;
}

class CardNumberInputFormatter extends TextInputFormatter {
  const CardNumberInputFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    final brand = cardBrandOf(digits);
    final capped = digits.length > brand.maxDigits
        ? digits.substring(0, brand.maxDigits)
        : digits;

    final buffer = StringBuffer();
    var i = 0;
    for (final group in brand.groups) {
      if (i >= capped.length) break;
      if (i > 0) buffer.write(' ');
      final end = (i + group).clamp(0, capped.length);
      buffer.write(capped.substring(i, end));
      i = end;
    }
    final text = buffer.toString();
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}

class ExpiryInputFormatter extends TextInputFormatter {
  const ExpiryInputFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final deleting = newValue.text.length < oldValue.text.length;

    if (deleting &&
        oldValue.text == '${newValue.text}/' &&
        !newValue.text.contains('/')) {
      final d = newValue.text.replaceAll(RegExp(r'\D'), '');
      final trimmed = d.isEmpty ? d : d.substring(0, d.length - 1);
      return TextEditingValue(
        text: trimmed,
        selection: TextSelection.collapsed(offset: trimmed.length),
      );
    }

    var digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    if (digits.length > 4) digits = digits.substring(0, 4);

    if (digits.length >= 2) {
      final mm = int.tryParse(digits.substring(0, 2)) ?? 0;
      if (mm == 0) {
        digits = '01${digits.substring(2)}';
      } else if (mm > 12) {
        digits = '12${digits.substring(2)}';
      }
    } else if (digits.length == 1 && int.parse(digits) > 1) {
      digits = '0$digits';
    }

    final keepBare =
        deleting && digits.length == 2 && oldValue.text.length <= 3;
    final text = switch (digits.length) {
      < 2 => digits,
      2 => keepBare ? digits : '$digits/',
      _ => '${digits.substring(0, 2)}/${digits.substring(2)}',
    };
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}

({int month, int year})? parseExpiry(String raw) {
  final d = raw.replaceAll(RegExp(r'\D'), '');
  if (d.length != 4) return null;
  final month = int.tryParse(d.substring(0, 2));
  final year = int.tryParse(d.substring(2));
  if (month == null || year == null) return null;
  if (month < 1 || month > 12) return null;
  return (month: month, year: 2000 + year);
}

bool expiryInFuture(int month, int year) {
  final firstOfNextMonth = month == 12
      ? DateTime(year + 1)
      : DateTime(year, month + 1);
  return firstOfNextMonth.isAfter(DateTime.now());
}

class CardBrandBadge extends StatelessWidget {
  const CardBrandBadge(this.brand, {super.key});

  final CardBrand brand;

  @override
  Widget build(BuildContext context) {
    if (brand == CardBrand.unknown) {
      return const Icon(Icons.credit_card, size: 20);
    }
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Center(
        widthFactor: 1,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: theme.colorScheme.secondaryContainer,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            brand.label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSecondaryContainer,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}
