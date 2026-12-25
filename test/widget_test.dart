import 'package:flutter_test/flutter_test.dart';
import 'package:nobat_native/main.dart';

void main() {
  testWidgets('application root builds', (tester) async {
    await tester.pumpWidget(const NobatApp());
    expect(find.byType(NobatApp), findsOneWidget);
  });
}
