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
}
