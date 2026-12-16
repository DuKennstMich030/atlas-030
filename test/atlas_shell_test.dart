import 'package:atlas_030/main.dart';
import 'package:atlas_030/providers/atlas_provider.dart';
import 'package:atlas_030/screens/home_launcher_screen.dart';
import 'package:atlas_030/services/atlas_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
    'Shell uses supplied state and navigates from the Tactical Deck',
    (tester) async {
      _useHandheldViewport(tester);
      final state = AtlasState();
      await tester.pumpWidget(AtlasApp(state: state));
      expect(
        Provider.of<AtlasState>(
          tester.element(find.byType(AtlasShell)),
          listen: false,
        ),
        same(state),
      );
      expect(state.isLoading, isFalse);
      expect(find.byType(HomeLauncherScreen), findsOneWidget);
      expect(find.text('TAKTIK-DECK'), findsOneWidget);
      expect(find.byKey(const ValueKey('atlas-tab-0')), findsNothing);

      await tester.tap(find.text('Codex'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Arsenal').first, findsOneWidget);
      expect(find.text('Fahrzeuge'), findsOneWidget);

      await tester.tap(find.text('Zum Taktik-Deck'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('TAKTIK-DECK'), findsOneWidget);
    },
  );

  testWidgets(
    'launcher search opens Taktik-Suche with matching results',
    (tester) async {
      _useHandheldViewport(tester);
      SharedPreferences.setMockInitialValues({});
      final state = AtlasState(
        repository: AtlasRepository(
          loadAsset: (path) => rootBundle.loadString(path, cache: false),
        ),
      );
      await state.load();
      await tester.pumpWidget(AtlasApp(state: state));

      await tester.tap(find.text('Orte, Codes, Fahrzeuge, Aufträge suchen…'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('TAKTIK-SUCHE'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'Hafenroller');
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        find.byKey(const ValueKey('atlas-search-result-vehicle-v01')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Taktik-Suche shows matching catalog results',
    (tester) async {
      _useHandheldViewport(tester);
      SharedPreferences.setMockInitialValues({});
      final state = AtlasState(
        repository: AtlasRepository(
          loadAsset: (path) => rootBundle.loadString(path, cache: false),
        ),
      );
      await state.load();
      expect(state.error, isNull);
      await tester.pumpWidget(AtlasApp(state: state));

      await tester.tap(find.text('Orte, Codes, Fahrzeuge, Aufträge suchen…'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('TAKTIK-SUCHE'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'Laternenpier');
      await tester.pump(const Duration(milliseconds: 300));
      final pinResult = find.byKey(
        const ValueKey('atlas-search-result-pin-p01'),
      );
      expect(pinResult, findsOneWidget);
    },
  );
}

void _useHandheldViewport(WidgetTester tester) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 844);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
}
