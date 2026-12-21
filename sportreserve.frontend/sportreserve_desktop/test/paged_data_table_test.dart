import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';
import 'package:sportreserve_desktop/widgets/paged_data_table.dart';

void main() {
  final pages = <int>[];
  var retried = false;

  Future<void> pumpTable(
    WidgetTester tester, {
    List<String> rows = const ['Mostar', 'Sarajevo'],
    int totalCount = 47,
    int page = 1,
    String? errorMessage,
  }) async {
    pages.clear();
    retried = false;
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: SingleChildScrollView(
            child: PagedDataTable<String>(
              columns: [PagedColumn('Naziv', (row) => Text(row))],
              rows: rows,
              totalCount: totalCount,
              page: page,
              pageSize: 20,
              onPageChanged: pages.add,
              emptyMessage: 'Nema zapisa za zadanu pretragu.',
              errorMessage: errorMessage,
              onRetry: () => retried = true,
            ),
          ),
        ),
      ),
    );
  }

  ButtonStyleButton pageButton(WidgetTester tester, String tooltip) =>
      tester.widget<ButtonStyleButton>(
        find.descendant(
          of: find.byTooltip(tooltip),
          matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
        ),
      );

  testWidgets('prikazuje redove, naslove velikim slovima i raspon zapisa', (
    tester,
  ) async {
    await pumpTable(tester, page: 2);

    expect(find.text('NAZIV'), findsOneWidget);
    expect(find.text('Mostar'), findsOneWidget);
    expect(find.text('Prikazano 21–40 od 47'), findsOneWidget);
  });

  testWidgets('na prvoj stranici "prethodna" je onemogućena', (tester) async {
    await pumpTable(tester);

    expect(find.text('Prikazano 1–20 od 47'), findsOneWidget);
    expect(pageButton(tester, 'Prethodna stranica').onPressed, isNull);

    await tester.tap(find.byTooltip('Sljedeća stranica'));
    expect(pages, [2]);
  });

  testWidgets('na posljednjoj stranici "sljedeća" je onemogućena', (
    tester,
  ) async {
    await pumpTable(tester, page: 3);

    expect(find.text('Prikazano 41–47 od 47'), findsOneWidget);
    expect(pageButton(tester, 'Sljedeća stranica').onPressed, isNull);

    await tester.tap(find.text('1'));
    expect(pages, [1]);
  });

  testWidgets('prazna lista prikazuje poruku bez podnožja', (tester) async {
    await pumpTable(tester, rows: const [], totalCount: 0);

    expect(find.text('Nema zapisa za zadanu pretragu.'), findsOneWidget);
    expect(find.textContaining('Prikazano'), findsNothing);
  });

  testWidgets('greška nudi ponovni pokušaj', (tester) async {
    await pumpTable(tester, errorMessage: 'Server nije dostupan.');

    expect(find.text('Server nije dostupan.'), findsOneWidget);
    expect(find.text('Mostar'), findsNothing);
    await tester.tap(find.text('Pokušaj ponovo'));
    expect(retried, isTrue);
  });
}
