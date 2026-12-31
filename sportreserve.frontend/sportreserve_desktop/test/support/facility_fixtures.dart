import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

import 'auth_overrides.dart';
import 'fake_backend.dart';

Map<String, Object?> referenceJson(int id, String name, {bool active = true}) =>
    {'id': id, 'name': name, 'isActive': active};

Map<String, Object?> facilityJson(
  int id,
  String name, {
  int cityId = 11,
  String cityName = 'Mostar',
  List<String> sports = const ['Mali fudbal', 'Košarka'],
  int courtCount = 2,
  bool active = true,
}) => {
  'id': id,
  'name': name,
  'cityId': cityId,
  'cityName': cityName,
  'address': 'Bulevar 12',
  'description': null,
  'phone': '036 123 456',
  'workingHours': 'Pon–Ned 08–22',
  'isActive': active,
  'sports': sports,
  'courtCount': courtCount,
};

Map<String, Object?> courtJson(
  int id,
  String name, {
  int facilityId = 1,
  String facilityName = 'SC Neretva',
  int surfaceTypeId = 31,
  String surfaceTypeName = 'Umjetna trava',
  num price = 60,
  bool active = true,
}) => {
  'id': id,
  'name': name,
  'sportsFacilityId': facilityId,
  'sportsFacilityName': facilityName,
  'sportId': 21,
  'sportName': 'Mali fudbal',
  'surfaceTypeId': surfaceTypeId,
  'surfaceTypeName': surfaceTypeName,
  'courtTypeId': 41,
  'courtTypeName': 'Otvoreni',
  'capacity': 10,
  'slotDurationMinutes': 60,
  'price': price,
  'isActive': active,
};

/// Šifarnici koje forme i filteri objekata i terena čitaju, svi s po jednim aktivnim zapisom.
void stubLookups(FakeBackend backend) {
  const lookups = {
    'cities': (11, 'Mostar'),
    'sports': (21, 'Mali fudbal'),
    'surface-types': (31, 'Umjetna trava'),
    'court-types': (41, 'Otvoreni'),
  };
  for (final MapEntry(key: resource, value: (id, name)) in lookups.entries) {
    backend.responses['GET /$resource'] = (_) =>
        jsonResponse(pageJson([referenceJson(id, name)]), 200);
  }
}

Future<void> pumpDesktopPage(
  WidgetTester tester,
  FakeBackend backend,
  Widget page, {
  // Testni font (Ahem) ima široke znakove, pa tabela s akcijama traži širi prozor nego stvarni font.
  Size size = const Size(2400, 1400),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: authOverrides(
        storage: MemorySessionStorage(),
        handler: backend.handle,
      ),
      child: MaterialApp(
        theme: AppTheme.light(),
        locale: appLocale,
        supportedLocales: const [appLocale],
        localizationsDelegates: appLocalizationsDelegates,
        home: Scaffold(body: page),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Bira [option] u padajućoj listi forme s rednim brojem [index] u otvorenom dijalogu.
Future<void> selectInDialog(
  WidgetTester tester,
  int index,
  String option,
) async {
  await tester.tap(
    find
        .descendant(
          of: find.byType(Dialog),
          matching: find.byType(DropdownButtonFormField<int>),
        )
        .at(index),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text(option).last);
  await tester.pumpAndSettle();
}

/// Tekstualna polja otvorenog dijaloga, redom.
Finder dialogFields() => find.descendant(
  of: find.byType(Dialog),
  matching: find.byType(TextFormField),
);

/// Uz filter "Aktivni" deaktivira jedini zapis druge stranice liste [path]; lista se mora vratiti na prvu.
Future<void> expectPreviousPageAfterDeactivation(
  WidgetTester tester,
  FakeBackend backend,
  String path,
) async {
  String? lastPage() =>
      backend.sent('GET', path).last.url.queryParameters['page'];

  await tester.tap(find.text('Svi statusi'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Aktivni').last);
  await tester.pumpAndSettle();
  await tester.tap(find.byTooltip('Sljedeća stranica'));
  await tester.pumpAndSettle();
  expect(lastPage(), '2');

  await tester.tap(find.text('Deaktiviraj'));
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(FilledButton, 'Deaktiviraj'));
  await tester.pumpAndSettle();
  expect(lastPage(), '1');
}
