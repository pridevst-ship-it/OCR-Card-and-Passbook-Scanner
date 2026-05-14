class BankDetails {
  const BankDetails({
    this.accountHolderName,
    this.accountNumber,
    this.ifscCode,
  });

  final String? accountHolderName;
  final String? accountNumber;
  final String? ifscCode;

  bool get hasData =>
      accountHolderName != null || accountNumber != null || ifscCode != null;
}

BankDetails parsePassbook(String rawText) {
  final lines = _cleanLines(rawText);

  return BankDetails(
    accountHolderName: _extractAccountHolderName(lines),
    accountNumber: _extractAccountNumber(lines),
    ifscCode: _extractIfsc(rawText),
  );
}

String? _extractIfsc(String rawText) {
  final text = rawText.toUpperCase().replaceAll(RegExp(r'\s+'), ' ');
  final match = RegExp(r'\b[A-Z]{4}0[A-Z0-9]{6}\b').firstMatch(text);
  return match?.group(0);
}

String? _extractAccountNumber(List<String> lines) {
  final candidates = <_NumberCandidate>[];

  for (var index = 0; index < lines.length; index++) {
    final line = lines[index];
    final isAccountLine = _isAccountLine(line);
    final numbers = _numbersFromLine(line);

    for (final number in numbers) {
      candidates.add(
        _NumberCandidate(
          number: number,
          score: _scoreNumberCandidate(number, line, isAccountLine),
        ),
      );
    }

    if (isAccountLine && numbers.isEmpty && index + 1 < lines.length) {
      for (final number in _numbersFromLine(lines[index + 1])) {
        candidates.add(
          _NumberCandidate(
            number: number,
            score: _scoreNumberCandidate(number, lines[index + 1], true) - 4,
          ),
        );
      }
    }
  }

  if (candidates.isEmpty) {
    return null;
  }

  candidates.sort((a, b) {
    final scoreComparison = b.score.compareTo(a.score);
    if (scoreComparison != 0) {
      return scoreComparison;
    }
    return b.number.length.compareTo(a.number.length);
  });

  return candidates.first.number;
}

bool _isAccountLine(String line) {
  return RegExp(
    r'\b(ACCOUNT|ACCT|A/C|A C|ACC\.?|ACCOUNT\s*NO|A\/C\s*NO)\b',
  ).hasMatch(line);
}

List<String> _numbersFromLine(String line) {
  final text = _normaliseOcrDigits(line);
  final matches = RegExp(r'(?<!\d)\d[\d\s\-]{6,24}\d(?!\d)').allMatches(text);
  final numbers = <String>{};

  for (final match in matches) {
    final number = match.group(0)!.replaceAll(RegExp(r'\D'), '');
    if (number.length >= 8 && number.length <= 18) {
      numbers.add(number);
    }
  }

  return numbers.toList();
}

int _scoreNumberCandidate(
  String number,
  String sourceLine,
  bool isAccountLine,
) {
  var score = number.length;

  if (isAccountLine) {
    score += 70;
  }
  if (sourceLine.contains(RegExp(r'\b(SAVINGS|CURRENT|SB|CA)\b'))) {
    score += 8;
  }
  if (sourceLine.contains(
    RegExp(r'\b(MICR|CIF|CUSTOMER|PHONE|MOBILE|PIN|DATE)\b'),
  )) {
    score -= 25;
  }
  if (_looksLikeDate(number)) {
    score -= 30;
  }
  if (number.length == 10 &&
      RegExp(r'^[6-9]').hasMatch(number) &&
      !isAccountLine) {
    score -= 12;
  }

  return score;
}

bool _looksLikeDate(String number) {
  if (number.length != 8) {
    return false;
  }

  final day = int.tryParse(number.substring(0, 2));
  final month = int.tryParse(number.substring(2, 4));
  final year = int.tryParse(number.substring(4));

  return day != null &&
      month != null &&
      year != null &&
      day >= 1 &&
      day <= 31 &&
      month >= 1 &&
      month <= 12 &&
      year >= 1900 &&
      year <= 2099;
}

String? _extractAccountHolderName(List<String> lines) {
  for (var i = 0; i < lines.length; i++) {
    final line = lines[i];
    final labelMatch = RegExp(
      r'\b(NAME|CUSTOMER\s*NAME|ACCOUNT\s*HOLDER|A/C\s*HOLDER)\b',
    ).firstMatch(line);

    if (labelMatch == null) {
      continue;
    }

    final afterLabel = line
        .substring(labelMatch.end)
        .replaceFirst(RegExp(r'^[:\-\s]+'), '');
    if (_looksLikeName(afterLabel)) {
      return _cleanName(afterLabel);
    }

    if (i + 1 < lines.length && _looksLikeName(lines[i + 1])) {
      return _cleanName(lines[i + 1]);
    }
  }

  for (final line in lines) {
    if (_looksLikeName(line)) {
      return _cleanName(line);
    }
  }

  return null;
}

bool _looksLikeName(String line) {
  final cleaned = _cleanName(line);
  if (cleaned.length < 5 || RegExp(r'\d').hasMatch(cleaned)) {
    return false;
  }

  final blockedWords = RegExp(
    r'\b(BANK|BRANCH|ADDRESS|IFSC|MICR|ACCOUNT|ACCT|PASSBOOK|CUSTOMER|'
    r'CIF|PHONE|MOBILE|EMAIL|NOMINEE|BALANCE|DATE|SAVINGS|CURRENT)\b',
  );
  if (blockedWords.hasMatch(cleaned)) {
    return false;
  }

  final words = cleaned.split(' ').where((word) => word.length > 1).toList();
  return words.length >= 2 && words.length <= 5;
}

String _cleanName(String value) {
  return value
      .toUpperCase()
      .replaceAll(RegExp(r'[^A-Z .]'), ' ')
      .replaceAll(RegExp(r'\b(MR|MRS|MS|MISS|SHRI|SMT)\.?\s+'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

List<String> _cleanLines(String rawText) {
  return rawText
      .toUpperCase()
      .split(RegExp(r'\r?\n'))
      .map((line) => line.replaceAll(RegExp(r'\s+'), ' ').trim())
      .where((line) => line.isNotEmpty)
      .toList();
}

String _normaliseOcrDigits(String value) {
  return value
      .toUpperCase()
      .replaceAll(RegExp('[OoQ]'), '0')
      .replaceAll(RegExp('[IiLl|]'), '1')
      .replaceAll('S', '5')
      .replaceAll('B', '8');
}

class _NumberCandidate {
  const _NumberCandidate({required this.number, required this.score});

  final String number;
  final int score;
}
