import 'package:assignment/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('shows scanner controls', (tester) async {
    await tester.pumpWidget(const CardPassbookScannerApp());

    expect(find.text('OCR Data Scanner'), findsOneWidget);
    expect(find.text('Card'), findsOneWidget);
    expect(find.text('Passbook'), findsOneWidget);
    expect(find.text('Camera'), findsOneWidget);
    expect(find.text('Gallery'), findsOneWidget);
  });
}
