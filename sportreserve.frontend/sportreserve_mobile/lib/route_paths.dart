/// Putanje ruta van donje navigacije (tabovi su u `mobileTabs`).
const String loginPath = '/login';
const String registerPath = '/register';
const String forgotPasswordPath = '/forgot-password';
const String facilitiesPath = '/facilities';
const String profilePath = '/profile';

String facilityDetailsPath(int id) => '$facilitiesPath/$id';

/// Termini objekta; [courtId] je teren izabran na detaljima.
String facilitySlotsPath(int id, {int? courtId}) =>
    '${facilityDetailsPath(id)}/slots${courtId == null ? '' : '?courtId=$courtId'}';
