import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

void main() {
  bool? result;

  // Otvara dijalog brisanja; rezultat završi u [result].
  Future<void> openDialog(WidgetTester tester, {Widget? content}) async {
    result = null;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async => result = await showConfirmDialog(
                context,
                title: 'Obrisati grad?',
                message: 'Grad Mostar će biti trajno obrisan.',
                confirmLabel: 'Obriši',
                destructive: true,
                content: content,
              ),
              child: const Text('Otvori'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Otvori'));
    await tester.pumpAndSettle();
  }

  Future<void> closeWith(WidgetTester tester, Finder button) async {
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.text('Obrisati grad?'), findsNothing);
  }

  testWidgets('prikazuje naslov i poruku, a potvrda vraća true', (
    tester,
  ) async {
    await openDialog(tester);
    expect(find.text('Obrisati grad?'), findsOneWidget);
    expect(find.text('Grad Mostar će biti trajno obrisan.'), findsOneWidget);

    await closeWith(tester, find.text('Obriši'));
    expect(result, isTrue);
  });

  testWidgets('"Odustani" vraća false', (tester) async {
    await openDialog(tester);
    await closeWith(tester, find.text('Odustani'));
    expect(result, isFalse);
  });

  testWidgets('"X" gore desno vraća false', (tester) async {
    await openDialog(tester);
    await closeWith(tester, find.byTooltip('Zatvori'));
    expect(result, isFalse);
  });

  testWidgets('dodatni sadržaj stoji ispod poruke', (tester) async {
    await openDialog(tester, content: const Text('Razlog'));
    expect(
      tester.getTopLeft(find.text('Razlog')).dy,
      greaterThan(
        tester
            .getBottomLeft(find.text('Grad Mostar će biti trajno obrisan.'))
            .dy,
      ),
    );

    await closeWith(tester, find.text('Obriši'));
    expect(result, isTrue);
  });

  testWidgets('dugme potvrde nepovratne akcije je crveno', (tester) async {
    await openDialog(tester);
    final button = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Obriši'),
    );
    expect(button.style?.backgroundColor?.resolve({}), SrColors.light.danger);
  });
}
