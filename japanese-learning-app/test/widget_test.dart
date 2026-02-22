import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:japanese_learning_app/main.dart';
import 'package:japanese_learning_app/screens/vocabulary_list_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('App starts and HomePage shows title and navigates to vocabulary', (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());

    // Home page title
    expect(find.text('Japanese Learning App'), findsOneWidget);

    // There should be a TextField for the YouTube URL
    expect(find.byType(TextField), findsOneWidget);

    // Tap the vocab icon in the app bar to navigate
    await tester.tap(find.byIcon(Icons.list).first);
    await tester.pumpAndSettle();

    // Verify VocabularyListScreen is shown
    expect(find.text('My Vocabulary'), findsOneWidget);
  });
}