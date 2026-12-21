/// Kuda router preusmjerava s obzirom na prijavu; `null` znači "ostani".
///
/// Neprijavljen korisnik vidi samo javne rute (prijava, registracija, reset),
/// a prijavljen se s javne rute vraća na početnu stranicu.
String? authRedirect({
  required bool isLoggedIn,
  required String location,
  required Set<String> publicPaths,
  required String loginPath,
  required String homePath,
}) {
  final isPublic = publicPaths.contains(location);
  if (!isLoggedIn) return isPublic ? null : loginPath;
  return isPublic ? homePath : null;
}
