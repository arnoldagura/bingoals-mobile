import 'package:bingoals_mobile/app.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/fakes.dart';

void main() {
  testWidgets('signed out, the app opens on the sign-in screen', (
    tester,
  ) async {
    useFakeSecureStorage();
    await tester.pumpWidget(const ProviderScope(child: BingoalsApp()));
    expect(find.text('Bingoals'), findsOneWidget);

    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect(find.textContaining('Sign'), findsWidgets);
  });
}
