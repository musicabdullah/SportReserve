import 'package:flutter_test/flutter_test.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

// JSON je u obliku backend DTO-a (ReservationResponse, ReservationDetailsResponse); enumi su tekst.
Map<String, Object?> _listJson() => {
  'id': 7,
  'reservationNumber': 'R-2026-01482',
  'startUtc': '2026-12-28T18:00:00Z',
  'endUtc': '2026-12-28T19:00:00Z',
  'price': 60.0,
  'reservationStatusId': 2,
  'statusName': 'Potvrđena',
  'statusCode': 'Confirmed',
  'statusColor': '#1D4ED8',
  'courtId': 5,
  'courtName': 'Teren A',
  'sportName': 'Mali fudbal',
  'sportsFacilityId': 1,
  'sportsFacilityName': 'SC Neretva',
  'userId': 3,
  'userFullName': 'Amra Hodžić',
  'userEmail': 'amra@example.com',
};

void main() {
  test('Reservation čita stavku liste u UTC', () {
    final reservation = Reservation.fromJson(_listJson());

    expect(reservation.reservationNumber, 'R-2026-01482');
    expect(reservation.startUtc, DateTime.utc(2026, 12, 28, 18));
    expect(reservation.startUtc.isUtc, isTrue);
    expect(reservation.price, 60);
    expect(reservation.statusCode, ReservationStatus.confirmedCode);
  });

  test('ReservationDetails čita historiju i obavještenja, i prazna polja', () {
    final details = ReservationDetails.fromJson({
      ..._listJson(),
      'statusCode': null,
      'sportsFacilityAddress': 'Bulevar 1',
      'cityName': 'Mostar',
      'note': null,
      'holdExpiresUtc': '2026-12-20T10:10:00Z',
      'confirmedAt': null,
      'createdAt': '2026-12-20T10:00:00Z',
      'cancellationDeadlineUtc': '2026-12-28T16:00:00Z',
      'history': [
        {
          'changedAt': '2026-12-20T10:00:00Z',
          'oldStatusName': null,
          'newStatusName': 'Na čekanju',
          'newStatusColor': '#C2410C',
          'actor': 'User',
          'changedByName': 'Amra Hodžić',
          'reason': null,
        },
        {
          'changedAt': '2026-12-20T10:10:00Z',
          'oldStatusName': 'Na čekanju',
          'newStatusName': 'Otkazana',
          'newStatusColor': '#B91C1C',
          'actor': 'System',
          'changedByName': null,
          'reason': 'Rezervacija nije potvrđena na vrijeme',
        },
      ],
      'notifications': [
        {
          'type': 'ReservationCancelled',
          'status': 'Pending',
          'recipientEmail': 'amra@example.com',
          'attempts': 0,
          'createdAt': '2026-12-20T10:10:00Z',
          'sentAt': null,
        },
      ],
    });

    expect(details.statusCode, isNull);
    expect(details.note, isNull);
    expect(details.confirmedAt, isNull);
    expect(details.cityName, 'Mostar');
    expect(details.history.map((h) => h.actorLabel), ['Korisnik', 'Sistem']);
    expect(details.history.first.oldStatusName, isNull);
    expect(details.history.last.changedByName, isNull);
    expect(
      details.history.last.reason,
      'Rezervacija nije potvrđena na vrijeme',
    );
    final notification = details.notifications.single;
    expect(notification.typeLabel, 'Otkazivanje rezervacije');
    expect(notification.statusLabel, 'Čeka slanje');
    expect(notification.sentAt, isNull);
  });

  test('labele pokrivaju sve vrijednosti enuma, a nepoznata ostaje tekst', () {
    ReservationHistoryEntry entry(String actor) => ReservationHistoryEntry(
      changedAt: DateTime.utc(2026),
      oldStatusName: null,
      newStatusName: 'Potvrđena',
      newStatusColor: '#1D4ED8',
      actor: actor,
      changedByName: null,
      reason: null,
    );
    ReservationNotification notification(String type, String status) =>
        ReservationNotification(
          type: type,
          status: status,
          recipientEmail: 'a@b.ba',
          attempts: 1,
          createdAt: DateTime.utc(2026),
          sentAt: null,
        );

    expect(entry('Admin').actorLabel, 'Administrator');
    expect(entry('Robot').actorLabel, 'Robot');
    expect(
      [
        'PasswordReset',
        'ReservationConfirmed',
        'AccountDeactivated',
        'Novi',
      ].map((type) => notification(type, 'Sent').typeLabel),
      ['Reset lozinke', 'Potvrda rezervacije', 'Deaktivacija računa', 'Novi'],
    );
    expect(
      [
        'Sent',
        'Failed',
        'Novi',
      ].map((status) => notification('PasswordReset', status).statusLabel),
      ['Poslan', 'Nije poslan', 'Novi'],
    );
  });
}
