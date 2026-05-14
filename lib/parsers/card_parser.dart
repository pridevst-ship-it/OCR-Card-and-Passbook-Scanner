class CardDetails {
  const CardDetails({this.cardNumber, this.expiryDate, this.cardHolderName});

  final String? cardNumber;
  final String? expiryDate;
  final String? cardHolderName;

  bool get hasData =>
      cardNumber != null || expiryDate != null || cardHolderName != null;

  String get maskedNumber {
    final number = cardNumber;
    if (number == null || number.length < 4) {
      return 'Not found';
    }

    final lastFour = number.substring(number.length - 4);
    final maskedLength = number.length - 4;
    final buffer = StringBuffer();

    for (var i = 0; i < maskedLength; i++) {
      buffer.write('X');
      if ((i + 1) % 4 == 0) {
        buffer.write(' ');
      }
    }
    buffer.write(lastFour);

    return buffer.toString().trim();
  }
}

CardDetails parseCard(String rawText) {
  final lines = _cleanLines(rawText);

  return CardDetails(
    cardNumber: _extractCardNumber(rawText),
    expiryDate: _extractExpiry(rawText),
    cardHolderName: _extractCardHolderName(lines),
  );
}

bool isValidCard(String cardNumber) {
  final digits = cardNumber.replaceAll(RegExp(r'\D'), '');
  if (digits.length < 13 || digits.length > 19) {
    return false;
  }

  var sum = 0;
  var shouldDouble = false;

  for (var i = digits.length - 1; i >= 0; i--) {
    var digit = int.parse(digits[i]);
    if (shouldDouble) {
      digit *= 2;
      if (digit > 9) {
        digit -= 9;
      }
    }
    sum += digit;
    shouldDouble = !shouldDouble;
  }

  return sum % 10 == 0;
}

String? _extractCardNumber(String rawText) {
  final text = rawText.toUpperCase();
  final candidatePattern = RegExp(r'[0-9OQDISBIL|\s\-]{13,48}');
  final candidates = <String>{};

  for (final match in candidatePattern.allMatches(text)) {
    final digits = _digitsFromOcr(match.group(0)!);
    if (digits.length >= 13 && digits.length <= 19 && isValidCard(digits)) {
      candidates.add(digits);
    }
  }

  if (candidates.isEmpty) {
    final compactDigits = _digitsFromOcr(text);
    for (var start = 0; start < compactDigits.length; start++) {
      for (var length = 13; length <= 19; length++) {
        final end = start + length;
        if (end > compactDigits.length) {
          continue;
        }
        final candidate = compactDigits.substring(start, end);
        if (isValidCard(candidate)) {
          candidates.add(candidate);
        }
      }
    }
  }

  if (candidates.isEmpty) {
    return null;
  }

  return candidates.reduce(
    (best, next) => next.length > best.length ? next : best,
  );
}

String? _extractExpiry(String rawText) {
  final text = _normaliseOcrDigits(rawText.toUpperCase());
  final separatedPattern = RegExp(
    r'\b(0[1-9]|1[0-2])\s*[/\-]\s*(\d{2}|\d{4})\b',
  );
  final separatedMatch = separatedPattern.firstMatch(text);
  if (separatedMatch != null) {
    return _formatExpiry(separatedMatch.group(1)!, separatedMatch.group(2)!);
  }

  final compactPattern = RegExp(r'(?<!\d)(0[1-9]|1[0-2])(\d{2})(?!\d)');
  for (final match in compactPattern.allMatches(text)) {
    final year = int.parse(match.group(2)!);
    if (year <= 49) {
      return _formatExpiry(match.group(1)!, match.group(2)!);
    }
  }

  return null;
}

String _formatExpiry(String month, String year) {
  final twoDigitYear = year.length == 4 ? year.substring(2) : year;
  return '$month/$twoDigitYear';
}

String? _extractCardHolderName(List<String> lines) {
  for (var i = 0; i < lines.length; i++) {
    final line = lines[i];
    if (RegExp(r'\b(CARD\s*HOLDER|NAME)\b').hasMatch(line)) {
      final inline = line
          .replaceAll(RegExp(r'.*\b(CARD\s*HOLDER|NAME)\b\s*[:\-]?\s*'), '')
          .trim();
      if (_looksLikePersonName(inline)) {
        return inline;
      }
      if (i + 1 < lines.length && _looksLikePersonName(lines[i + 1])) {
        return lines[i + 1];
      }
    }
  }

  final possibleNames = lines.where(_looksLikePersonName).toList();
  if (possibleNames.isEmpty) {
    return null;
  }

  possibleNames.sort((a, b) => b.length.compareTo(a.length));
  return possibleNames.first;
}

bool _looksLikePersonName(String line) {
  final cleaned = line
      .replaceAll(RegExp(r'[^A-Z .]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  if (cleaned.length < 5 || cleaned.contains(RegExp(r'\d'))) {
    return false;
  }

  final blockedWords = RegExp(
    r'\b(VISA|RUPAY|MASTERCARD|VALID|THRU|EXP|DEBIT|CREDIT|CARD|BANK|'
    r'PLATINUM|GOLD|SIGNATURE|MEMBER|SINCE|CUSTOMER|SERVICE|PREPAID)\b',
  );
  if (blockedWords.hasMatch(cleaned)) {
    return false;
  }

  final words = cleaned.split(' ').where((word) => word.length > 1).toList();
  return words.length >= 2 && words.length <= 4;
}

List<String> _cleanLines(String rawText) {
  return rawText
      .toUpperCase()
      .split(RegExp(r'\r?\n'))
      .map((line) => line.replaceAll(RegExp(r'\s+'), ' ').trim())
      .where((line) => line.isNotEmpty)
      .toList();
}

String _digitsFromOcr(String value) {
  return _normaliseOcrDigits(value).replaceAll(RegExp(r'\D'), '');
}

String _normaliseOcrDigits(String value) {
  return value
      .replaceAll(RegExp('[OoQ]'), '0')
      .replaceAll(RegExp('[IiLl|]'), '1')
      .replaceAll('S', '5')
      .replaceAll('B', '8')
      .replaceAll('D', '0');
}
