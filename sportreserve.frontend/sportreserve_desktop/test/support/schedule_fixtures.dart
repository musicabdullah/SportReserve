import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_desktop/features/schedule/data/local_time.dart';
import 'package:sportreserve_desktop/widgets/picker_fields.dart';

Map<String, Object?> scheduleJson(
  int id, {
  int courtId = 5,
  String day = 'Monday',
  String start = '08:00:00',
  String end = '10:00:00',
}) => {
  'id': id,
  'courtId': courtId,
  'dayOfWeek': day,
  'startTime': start,
  'endTime': end,
};

Map<String, Object?> blockJson(
  int id, {
  required DateTime date,
  int courtId = 5,
  String courtName = 'Teren A',
  String start = '18:00:00',
  String end = '20:00:00',
  String? note,
}) => {
  'id': id,
  'courtId': courtId,
  'courtName': courtName,
  'sportsFacilityId': 1,
  'sportsFacilityName': 'SC Neretva',
  'date': dateJson(date),
  'startTime': start,
  'endTime': end,
  'blockReasonId': 61,
  'blockReasonName': 'Održavanje',
  'note': note,
};

/// Padajuće liste na ekranu: forme i raspored imaju `int`, a filteri `int?` (stavka "Svi …").
Finder pageDropdowns() =>
    find.byWidgetPredicate((widget) => widget is DropdownButtonFormField);

/// Bira [option] u padajućoj listi s rednim brojem [index] na ekranu (van dijaloga).
Future<void> selectOnPage(WidgetTester tester, int index, String option) async {
  await tester.tap(pageDropdowns().at(index));
  await tester.pumpAndSettle();
  await tester.tap(find.text(option).last);
  await tester.pumpAndSettle();
}

/// Polja tipa [type]: u otvorenom dijalogu forme ako postoji, inače na ekranu.
Finder _fieldsOf(Type type) {
  final dialog = find.byType(Dialog);
  return dialog.evaluate().isEmpty
      ? find.byType(type)
      : find.descendant(of: dialog, matching: find.byType(type));
}

/// Otvara picker vremena s rednim brojem [index] i prihvata ponuđeno vrijeme.
Future<void> acceptTimePicker(WidgetTester tester, int index) async {
  await tester.tap(_fieldsOf(TimePickerField).at(index));
  await tester.pumpAndSettle();
  await tester.tap(
    find
        .descendant(
          of: find.byType(TimePickerDialog),
          matching: find.byType(TextButton),
        )
        .last,
  );
  await tester.pumpAndSettle();
}

/// Otvara picker datuma s rednim brojem [index] i prihvata ponuđeni (današnji) datum.
Future<void> acceptDatePicker(WidgetTester tester, int index) async {
  await tester.tap(_fieldsOf(DatePickerField).at(index));
  await tester.pumpAndSettle();
  await tester.tap(
    find
        .descendant(
          of: find.byType(DatePickerDialog),
          matching: find.byType(TextButton),
        )
        .last,
  );
  await tester.pumpAndSettle();
}
