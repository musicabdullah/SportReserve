import 'package:http/http.dart' as http;

import 'auth_overrides.dart';
import 'fake_backend.dart';

Map<String, Object?> facilityJson(
  int id,
  String name, {
  String cityName = 'Mostar',
  String address = 'Bulevar 12',
  List<String> sports = const ['Košarka', 'Mali fudbal'],
  int courtCount = 3,
  num minPrice = 30,
}) => {
  'id': id,
  'name': name,
  'cityName': cityName,
  'address': address,
  'sports': sports,
  'courtCount': courtCount,
  'minPrice': minPrice,
};

Map<String, Object?> recommendationJson(
  int id,
  String name,
  List<String> reasons,
) => {'facility': facilityJson(id, name), 'reasons': reasons};

Map<String, Object?> courtJson(
  int id,
  String name,
  String sportName, {
  num price = 60,
}) => {
  'id': id,
  'name': name,
  'sportName': sportName,
  'surfaceTypeName': 'Umjetna trava',
  'courtTypeName': 'Otvoreni',
  'capacity': 10,
  'slotDurationMinutes': 60,
  'price': price,
};

Map<String, Object?> facilityDetailsJson({
  int id = 1,
  String name = 'SC Neretva',
  String address = 'Bulevar 12',
  String? description = 'Tereni sa svlačionicama.',
  String workingHours = '08:00 – 23:00',
  List<Map<String, Object?>>? courts,
}) => {
  'id': id,
  'name': name,
  'cityName': 'Mostar',
  'address': address,
  'description': description,
  'phone': '036 555 120',
  'workingHours': workingHours,
  'courts':
      courts ??
      [
        courtJson(101, 'Teren A', 'Mali fudbal'),
        courtJson(102, 'Teren B', 'Košarka', price: 50),
        courtJson(103, 'Teren C', 'Mali fudbal', price: 45),
      ],
};

final Map<String, Object?> _citiesPage = pageJson([
  {'id': 11, 'name': 'Mostar', 'postalCode': '88000', 'isActive': true},
  {'id': 12, 'name': 'Sarajevo', 'postalCode': '71000', 'isActive': true},
]);

final Map<String, Object?> _sportsPage = pageJson([
  {'id': 21, 'name': 'Košarka', 'description': null, 'isActive': true},
  {'id': 22, 'name': 'Tenis', 'description': null, 'isActive': true},
]);

/// Odgovor na zahtjeve koje početni ekran šalje čim se otvori; `null` za ostale rute.
http.Response? homeResponse(http.Request request) =>
    switch ('${request.method} ${request.url.path}') {
      'GET /facilities/public' => jsonResponse(
        pageJson([facilityJson(1, 'SC Neretva')]),
        200,
      ),
      'GET /recommendations' => jsonResponse(const <Object?>[], 200),
      'GET /cities' => jsonResponse(_citiesPage, 200),
      'GET /sports' => jsonResponse(_sportsPage, 200),
      _ => null,
    };

/// Prijavljen korisnik na početnom ekranu s jednim objektom; test zamijeni odgovor koji ga zanima.
FakeBackend homeBackend() {
  final backend = FakeBackend();
  backend.responses['GET /users/me'] = (_) => jsonResponse(userJson, 200);
  for (final path in [
    '/facilities/public',
    '/recommendations',
    '/cities',
    '/sports',
  ]) {
    backend.responses['GET $path'] = (request) => homeResponse(request)!;
  }
  return backend;
}
