import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';
import 'package:sportreserve_desktop/widgets/filter_bar.dart';

void main() {
  testWidgets('uska filter traka nema prekoračenja i javlja izabrani status', (
    tester,
  ) async {
    // Uzak prozor: polje statusa dobije manje mjesta nego što treba "Svi statusi".
    tester.view.physicalSize = const Size(480, 400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final searches = <(String, StatusFilter)>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: FilterBar(
            onSearch: (text, status) => searches.add((text, status)),
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Svi statusi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aktivni').last);
    await tester.pumpAndSettle();

    expect(searches, [('', StatusFilter.active)]);
  });

  testWidgets('dodatni filter javlja izabrani id i odmah pokreće pretragu', (
    tester,
  ) async {
    // Uzak prozor s dva dodatna filtera i dužim hintom pretrage.
    tester.view.physicalSize = const Size(720, 400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final searches = <(String, StatusFilter)>[];
    int? city;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: FilterBar(
            onSearch: (text, status) => searches.add((text, status)),
            searchHint: 'Naziv ili adresa objekta…',
            choices: [
              FilterChoice(
                label: 'Grad',
                allLabel: 'Svi gradovi',
                options: const [(id: 11, name: 'Mostar')],
                onChanged: (id) => city = id,
              ),
              FilterChoice(
                label: 'Sport',
                allLabel: 'Svi sportovi',
                options: const [],
                onChanged: (_) {},
              ),
            ],
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.text('Naziv ili adresa objekta…'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), 'Neretva');
    await tester.tap(find.text('Svi gradovi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mostar').last);
    await tester.pumpAndSettle();

    expect(city, 11);
    expect(searches, [('Neretva', StatusFilter.all)]);
  });
}
