# OCR Card and Passbook Scanner

Flutter assignment app for scanning physical credit/debit cards and bank passbooks, running OCR on-device, and converting noisy text into structured data with manual parsing logic.

## Features

- Camera scan for cards and passbooks
- Gallery upload for existing images
- On-device OCR using Google ML Kit text recognition
- Manual card parser for:
  - Card number
  - Expiry date
  - Card holder name when visible
- Manual passbook parser for:
  - Account holder name
  - Account number
  - IFSC code
- Luhn validation for card numbers
- Masked card number display
- Image preview, loading state, duplicate scan handling, and no-data error messages

## Steps to Run

```bash
flutter pub get
flutter run
```

Android is the primary target for this assignment. Run on a real device for camera and OCR testing:

```bash
flutter run -d <android-device-id>
```

Run tests:

```bash
flutter test
```

## Libraries Used

- `image_picker`: opens the device camera and allows gallery image selection.
- `google_mlkit_text_recognition`: performs on-device OCR.
- `flutter_test`: unit and widget testing.

No library is used for parsing card or bank data. The parser logic is implemented manually in:

- `lib/parsers/card_parser.dart`
- `lib/parsers/passbook_parser.dart`

## Parser Design

### Card Parser

`CardDetails parseCard(String rawText)`

- Normalizes common OCR mistakes in numeric areas, such as `O` to `0`, `I` to `1`, and `S` to `5`.
- Finds card number candidates with spaces, hyphens, or inconsistent OCR spacing.
- Validates every card number candidate with the manually implemented Luhn algorithm.
- Detects expiry formats like `12/25`, `12-25`, and `1225`.
- Uses simple keyword and line filtering to infer the card holder name.

### Passbook Parser

`BankDetails parsePassbook(String rawText)`

- Detects IFSC using the standard Indian IFSC pattern.
- Scores account number candidates instead of taking the first number, so CIF, mobile, MICR, and dates are less likely to be selected.
- Gives higher priority to numbers near labels like `Account`, `A/C`, or `Acct`.
- Extracts account holder name from labelled lines first, then falls back to clean person-name-like lines.

### Luhn Validation

`bool isValidCard(String cardNumber)`

- Removes non-digits.
- Rejects lengths outside 13 to 19 digits.
- Applies the Luhn checksum manually from right to left.

## Assumptions Made

- IFSC is Indian-format: four letters, zero, then six alphanumeric characters.
- Bank account numbers are treated as 8 to 18 digit numeric values.
- Card holder names and account holder names are expected to be Latin uppercase/lowercase OCR text.
- OCR quality can vary, so parser logic favors confidence and may leave fields empty rather than returning obviously invalid data.
- iOS permissions are configured, but Android is the mandatory and tested platform.

## Skipped and Why

- No backend service: the assignment explicitly disallows backend dependency.
- No parser library: all extraction rules are written manually.
- No custom camera overlay: `image_picker` keeps the implementation focused on OCR and parser logic within the assignment time limit.
- No persistent scan history: duplicate scan handling is done in-memory because persistence was not required.

## Tests

Tests are included for:

- Luhn validation
- Card parser
- Passbook parser
- Basic widget rendering

Run them with:

```bash
flutter test
```
