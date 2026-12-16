import 'package:atlas_030/main.dart';
import 'package:atlas_030/providers/atlas_provider.dart';
import 'package:atlas_030/screens/home_launcher_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('Shell uses supplied state and gives feedback on tab changes', (tester) async {
    final calls = <MethodCall>[];
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      calls.add(call);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));

    final state = AtlasState();
    await tester.pumpWidget(AtlasApp(state: state));
    expect(
      Provider.of<AtlasState>(tester.element(find.byType(AtlasShell)), listen: false),
      same(state),
    );
    expect(state.isLoading, isFalse);
    expect(find.byType(HomeLauncherScreen), findsOneWidget);

    await tester.tap(find.text('Codex'));
    await tester.pumpAndSettle();
    expect(find.text('Fahrzeuge'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('atlas-tab-0')));
    await tester.pumpAndSettle();
    expect(calls.where((call) => call.method == 'HapticFeedback.vibrate'), hasLength(1));

    await tester.tap(find.byKey(const ValueKey('atlas-tab-0')));
    await tester.pumpAndSettle();
    expect(calls.where((call) => call.method == 'HapticFeedback.vibrate'), hasLength(1));
  });

  testWidgets('launcher search opens catalog entries in their destinations', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final state = AtlasState();
    await state.load();
    await tester.pumpWidget(AtlasApp(state: state));

    await tester.tap(find.text('Orte, Codes, Fahrzeuge, Aufträge suchen…'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Hafenroller');
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('atlas-search-result-vehicle-v01')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Hafenroller'), findsOneWidget);
  });

  testWidgets('Discovery searches catalogs and opens matching destinations', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final state = AtlasState();
    await state.load();
    expect(state.error, isNull);
    await tester.pumpWidget(AtlasApp(state: state));

    await tester.tap(find.text('Orte, Codes, Fahrzeuge, Aufträge suchen…'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Hafenroller');
    await tester.pump();
    final vehicleResult = find.byKey(
      const ValueKey('atlas-search-result-vehicle-v01'),
    );
    await tester.ensureVisible(vehicleResult);
    await tester.tap(vehicleResult);
    await tester.pumpAndSettle();
    expect(find.text('Fahrzeuge'), findsOneWidget);
    expect(find.text('Hafenroller'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('atlas-tab-0')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byType(TextField));
    await tester.enterText(find.byType(TextField), 'Laternenpier');
    await tester.pump();
    final pinResult = find.byKey(
      const ValueKey('atlas-search-result-pin-p01'),
    );
    await tester.ensureVisible(pinResult);
    await tester.pumpAndSettle();
    await tester.tap(pinResult);
    await tester.pump();
    expect(state.selectedPin?.title, 'Laternenpier');
    expect(find.text('KARTE'), findsOneWidget);
  });
}
