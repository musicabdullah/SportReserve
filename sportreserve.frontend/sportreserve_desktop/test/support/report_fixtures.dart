/// `ReservationsBySportReportResponse` za decembar 2026.
Map<String, Object?> sportReportJson({bool empty = false}) => {
  'dateFrom': '2026-12-01',
  'dateTo': '2026-12-31',
  'rows': [
    if (!empty) ...[
      {
        'sportName': 'Mali fudbal',
        'totalCount': 4,
        'activeCount': 3,
        'cancelledCount': 1,
        'cancelledPercentage': 25,
        'sharePercentage': 66.7,
      },
      {
        'sportName': 'Košarka',
        'totalCount': 2,
        'activeCount': 2,
        'cancelledCount': 0,
        'cancelledPercentage': 0,
        'sharePercentage': 33.3,
      },
    ],
  ],
  'totalCount': empty ? 0 : 6,
  'activeCount': empty ? 0 : 5,
  'cancelledCount': empty ? 0 : 1,
  'cancelledPercentage': empty ? 0 : 16.7,
};

/// `ValueByFacilityReportResponse` za decembar 2026, s [rowCount] istih objekata.
Map<String, Object?> facilityReportJson({int rowCount = 1}) => {
  'dateFrom': '2026-12-01',
  'dateTo': '2026-12-31',
  'rows': [
    for (var i = 0; i < rowCount; i++)
      {
        'facilityName': 'Teniski klub Đurđevik Žepče',
        'cityName': 'Žepče',
        'reservationCount': 3,
        'totalValue': 1234.5,
        'averageValue': 411.5,
        'sharePercentage': 100,
      },
  ],
  'reservationCount': 3 * rowCount,
  'totalValue': 1234.5 * rowCount,
  'averageValue': 411.5,
};
