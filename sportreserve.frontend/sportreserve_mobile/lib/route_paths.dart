/// Putanje ruta van donje navigacije (tabovi su u `mobileTabs`).
const String loginPath = '/login';
const String registerPath = '/register';
const String forgotPasswordPath = '/forgot-password';
const String facilitiesPath = '/facilities';
const String reservationsPath = '/reservations';
const String profilePath = '/profile';
const String editProfilePath = '$profilePath/edit';
const String changePasswordPath = '$profilePath/password';
const String activityPath = '$profilePath/activity';

String facilityDetailsPath(int id) => '$facilitiesPath/$id';

String reservationDetailsPath(int id) => '$reservationsPath/$id';

/// Termini objekta; [courtId] je teren izabran na detaljima.
String facilitySlotsPath(int id, {int? courtId}) =>
    '${facilityDetailsPath(id)}/slots${courtId == null ? '' : '?courtId=$courtId'}';
