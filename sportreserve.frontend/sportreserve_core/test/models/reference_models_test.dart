import 'package:flutter_test/flutter_test.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

// JSON je u obliku backend DTO-a (SportReserve.Model/Responses, camelCase).
void main() {
  test('PagedResult čita stranicu i mapira stavke', () {
    final result = PagedResult.fromJson({
      'items': [
        {'id': 1, 'name': 'Tartan', 'isActive': true},
        {'id': 2, 'name': 'Parket', 'isActive': false},
      ],
      'totalCount': 47,
      'page': 2,
      'pageSize': 20,
    }, ReferenceItem.fromJson);

    expect(result.items.map((item) => item.name), ['Tartan', 'Parket']);
    expect(result.items.last.isActive, isFalse);
    expect(result.totalCount, 47);
    expect(result.page, 2);
    expect(result.pageSize, 20);
  });

  test('City čita poštanski broj i šalje request bez id-a', () {
    final city = City.fromJson({
      'id': 7,
      'name': 'Mostar',
      'postalCode': '88000',
      'isActive': true,
    });

    expect(city.postalCode, '88000');
    expect(city.isSystem, isFalse);
    expect(city.toRequestJson(), {
      'name': 'Mostar',
      'postalCode': '88000',
      'isActive': true,
    });
  });

  test('Sport prihvata opis null', () {
    final sport = Sport.fromJson({
      'id': 1,
      'name': 'Tenis',
      'description': null,
      'isActive': true,
    });

    expect(sport.description, isNull);
    expect(sport.toRequestJson(), {
      'name': 'Tenis',
      'description': null,
      'isActive': true,
    });
  });

  test('ReservationStatus ne šalje code ni isSystem', () {
    final status = ReservationStatus.fromJson({
      'id': 4,
      'name': 'Otkazana',
      'code': 'Cancelled',
      'description': null,
      'color': '#B91C1C',
      'countsTowardsValue': false,
      'isSystem': true,
      'isActive': true,
    });

    expect(status.isSystem, isTrue);
    expect(status.isCancelled, isTrue);
    expect(status.toRequestJson(), {
      'name': 'Otkazana',
      'description': null,
      'color': '#B91C1C',
      'countsTowardsValue': false,
      'isActive': true,
    });
  });

  test('status koji je dodao administrator nema kod', () {
    final status = ReservationStatus.fromJson({
      'id': 5,
      'name': 'Nije se pojavio',
      'code': null,
      'description': 'Korisnik nije došao.',
      'color': '#1D4ED8',
      'countsTowardsValue': true,
      'isSystem': false,
      'isActive': true,
    });

    expect(status.code, isNull);
    expect(status.isCancelled, isFalse);
  });

  test('Role čita isSystem i šalje samo naziv i status', () {
    final role = Role.fromJson({
      'id': 1,
      'name': 'Administrator',
      'isSystem': true,
      'isActive': true,
    });

    expect(role.isSystem, isTrue);
    expect(role.toRequestJson(), {'name': 'Administrator', 'isActive': true});
  });
}
