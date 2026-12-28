import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_mobile/app.dart';
import 'package:sportreserve_mobile/features/profile/data/profile_api.dart';

import 'auth_overrides.dart';
import 'fake_backend.dart';
import 'reservation_fixtures.dart';

/// Ispravan PNG od jednog piksela.
final Uint8List pngBytes = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

/// Galerija koja vraća [bytes], ili ništa kad korisnik odustane.
class FakeImagePicker extends Fake implements ImagePicker {
  FakeImagePicker(this.bytes);

  final Uint8List? bytes;

  @override
  Future<XFile?> pickImage({
    required ImageSource source,
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
    bool requestFullMetadata = true,
  }) async {
    final bytes = this.bytes;
    return bytes == null ? null : XFile.fromData(bytes);
  }
}

/// Stavka historije (`UserActivityItemResponse`) za rezervaciju 7.
Map<String, Object?> activityJson(
  String type, {
  String? reason,
  String facilityName = 'SC Neretva',
  String courtName = 'Teren A',
}) => {
  'occurredAt': DateTime(2026, 10, 14, 9, 12).toUtc().toIso8601String(),
  'type': type,
  'reservationId': 7,
  'reservationNumber': 'R-2026-00007',
  'sportsFacilityName': facilityName,
  'courtName': courtName,
  'sportName': 'Mali fudbal',
  'startUtc': DateTime(2026, 10, 16, 19).toUtc().toIso8601String(),
  'reason': reason,
};

http.Response activityResponse(
  List<Map<String, Object?>> items, {
  int completed = 0,
  int cancelled = 0,
  String? topSport,
}) => jsonResponse({
  'activities': pageJson(items),
  'summary': {
    'completedCount': completed,
    'cancelledCount': cancelled,
    'topSportName': topSport,
  },
}, 200);

/// Korisnik bez slike, s rezervacijom 7 i tri događaja u historiji.
FakeBackend profileBackend() {
  final backend = myReservationsBackend();
  backend.responses['GET /users/me/activity'] = (_) => activityResponse(
    [
      activityJson('Completed'),
      activityJson('Cancelled', reason: 'Promjena plana'),
      activityJson('Created'),
    ],
    completed: 5,
    cancelled: 2,
    topSport: 'Mali fudbal',
  );
  return backend;
}

/// Otvara tab Profil prijavljenog korisnika.
Future<void> openProfile(
  WidgetTester tester,
  FakeBackend backend, {
  Uint8List? picked,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ...authOverrides(
          storage: MemorySessionStorage(validToken()),
          handler: backend.handle,
        ),
        imagePickerProvider.overrideWithValue(FakeImagePicker(picked)),
      ],
      child: const MobileApp(),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(
    find.descendant(
      of: find.byType(NavigationBar),
      matching: find.text('Profil'),
    ),
  );
  await tester.pumpAndSettle();
}

void useLargeScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 2800);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
}
