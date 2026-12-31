import '../../../widgets/reference_dropdown.dart';
import '../../courts/data/court.dart';
import '../../reference_data/data/reference_api.dart';

/// Tereni objekta za dropdown, i neaktivni: raspored i blokade se pripremaju i prije aktivacije.
/// Prva stranica od [lookupPageSize], kao `loadLookup`.
Future<List<Court>> loadFacilityCourts(ReferenceApi api, int facilityId) async {
  final page = await api.search(
    'courts',
    Court.fromJson,
    page: 1,
    pageSize: lookupPageSize,
    filters: {'sportsFacilityId': '$facilityId'},
  );
  return page.items;
}

String courtLabel(Court court) =>
    court.isActive ? court.name : '${court.name} (neaktivan)';
