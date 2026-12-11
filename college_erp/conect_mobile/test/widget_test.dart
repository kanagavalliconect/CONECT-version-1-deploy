// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:conect_mobile/main.dart'; // This imports ConectApp

void main() {
  testWidgets('App loads and shows Splash Screen', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(const ProviderScope(child: ConectApp()));

    // Verify that the Splash Screen shows the app name 'Conect'
    // (The Splash screen has the text 'Conect' and 'Your Digital Campus')
    expect(find.text('Conect'), findsOneWidget);
    expect(find.text('Your Digital Campus'), findsOneWidget);

    // Let the splash 2s boot timer fire and settle the next route so the
    // test does not finish with a pending timer (which fails the test).
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
  });
}