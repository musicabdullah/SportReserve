import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

Widget _host(Widget child) => MaterialApp(
  theme: AppTheme.light(),
  home: Scaffold(body: child),
);

void main() {
  setUpAll(initializeAppFormatting);

  testWidgets('StatusChip prikazuje riječ u bojama varijante', (tester) async {
    await tester.pumpWidget(
      _host(const StatusChip(label: 'Otkazana', variant: StatusVariant.danger)),
    );

    final text = tester.widget<Text>(find.text('Otkazana'));
    expect(text.style?.color, SrColors.light.onDangerContainer);
    final box = tester.widget<DecoratedBox>(
      find
          .ancestor(
            of: find.text('Otkazana'),
            matching: find.byType(DecoratedBox),
          )
          .first,
    );
    expect(
      (box.decoration as BoxDecoration).color,
      SrColors.light.dangerContainer,
    );
  });

  testWidgets('StatusChip.colored prikazuje riječ u boji statusa na njenoj '
      'punoj nijansi', (tester) async {
    const color = Color(0xFF1D4ED8);
    await tester.pumpWidget(
      _host(const StatusChip.colored(label: 'Potvrđena', color: color)),
    );

    final text = tester.widget<Text>(find.text('Potvrđena'));
    expect(
      text.style?.color,
      StatusChip.shadeOf(color, SrColors.light.textPrimary),
    );
    final box = tester.widget<DecoratedBox>(
      find
          .ancestor(
            of: find.text('Potvrđena'),
            matching: find.byType(DecoratedBox),
          )
          .first,
    );
    final background = (box.decoration as BoxDecoration).color!;
    expect(background, StatusChip.tintOf(color, SrColors.light.surface));
    expect(background.a, 1.0);
  });

  testWidgets('PriceText prikazuje formatiranu cijenu', (tester) async {
    await tester.pumpWidget(_host(const PriceText(60)));
    expect(find.text('60,00 KM'), findsOneWidget);
  });

  testWidgets('EmptyState prikazuje poruku', (tester) async {
    await tester.pumpWidget(
      _host(const EmptyState(message: 'Nema rezervacija.')),
    );
    expect(find.text('Nema rezervacija.'), findsOneWidget);
  });

  testWidgets('ErrorState bez onRetry nema dugme', (tester) async {
    await tester.pumpWidget(_host(const ErrorState(message: 'Greška.')));
    expect(find.text('Greška.'), findsOneWidget);
    expect(find.byType(FilledButton), findsNothing);
  });

  testWidgets('ErrorState s onRetry ima dugme koje ga poziva', (tester) async {
    var retried = 0;
    await tester.pumpWidget(
      _host(ErrorState(message: 'Greška.', onRetry: () => retried++)),
    );

    await tester.tap(find.text('Pokušaj ponovo'));

    expect(retried, 1);
  });

  testWidgets('ConfigErrorApp prikazuje poruku konfiguracije', (tester) async {
    await tester.pumpWidget(
      const ConfigErrorApp(
        title: 'SportReserve',
        message: 'Adresa API-ja nije postavljena.',
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Adresa API-ja nije postavljena.'), findsOneWidget);
  });

  testWidgets('SrLogo učitava obje varijante znaka iz asseta paketa', (
    tester,
  ) async {
    for (final variant in SrLogoVariant.values) {
      await tester.pumpWidget(_host(SrLogo(height: 48, variant: variant)));
      final image = tester.widget<Image>(find.byType(Image)).image;
      final element = tester.element(find.byType(Image));
      Object? loadError;
      await tester.runAsync(
        () => precacheImage(
          image,
          element,
          onError: (error, _) => loadError = error,
        ),
      );
      await tester.pump();

      expect(loadError, isNull, reason: 'znak ${variant.name}');
      expect(find.bySemanticsLabel('SportReserve'), findsOneWidget);
    }
  });
}
