import 'package:material_ui/material_ui.dart';

class NavigationItem {
  const NavigationItem(this.group, this.title, this.path, this.icon);

  final String group;
  final String title;
  final String path;
  final IconData icon;
}

// Putanje koje i ruter koristi za izbor ekrana.
const String dashboardPath = '/dashboard';
const String facilitiesPath = '/facilities';
const String courtsPath = '/courts';
const String schedulePath = '/schedule';
const String reservationsPath = '/reservations';
const String usersPath = '/users';
const String citiesPath = '/cities';
const String sportsPath = '/sports';
const String referenceDataPath = '/reference-data';
const String reportsPath = '/reports';

/// Lijevi meni po mockupu 02. Iz ove liste se grade i meni i rute.
const List<NavigationItem> navigationItems = [
  NavigationItem(
    'Pregled',
    'Dashboard',
    dashboardPath,
    Icons.dashboard_outlined,
  ),
  NavigationItem(
    'Poslovanje',
    'Sportski objekti',
    facilitiesPath,
    Icons.stadium_outlined,
  ),
  NavigationItem('Poslovanje', 'Tereni', courtsPath, Icons.grid_view_outlined),
  NavigationItem(
    'Poslovanje',
    'Raspored i blokade',
    schedulePath,
    Icons.calendar_month_outlined,
  ),
  NavigationItem(
    'Poslovanje',
    'Rezervacije',
    reservationsPath,
    Icons.event_note_outlined,
  ),
  NavigationItem('Poslovanje', 'Korisnici', usersPath, Icons.people_outline),
  NavigationItem(
    'Referentni podaci',
    'Gradovi',
    citiesPath,
    Icons.location_city_outlined,
  ),
  NavigationItem(
    'Referentni podaci',
    'Sportovi',
    sportsPath,
    Icons.sports_soccer_outlined,
  ),
  NavigationItem(
    'Referentni podaci',
    'Ostali šifarnici',
    referenceDataPath,
    Icons.list_alt_outlined,
  ),
  NavigationItem(
    'Analiza',
    'Izvještaji',
    reportsPath,
    Icons.picture_as_pdf_outlined,
  ),
];

/// Putanja ekrana [path] koji pokazuje "Nazad" na ekran [from], s kojeg je otvoren.
String pathWithBack(
  String path, {
  required String from,
  Map<String, String> query = const {},
}) => Uri(path: path, queryParameters: {...query, 'from': from}).toString();

/// Ekran na koji vodi "Nazad", ili `null` kad ekran nije otvoren linkom s drugog ekrana.
NavigationItem? backItemFor(Uri uri) {
  final from = uri.queryParameters['from'];
  if (from == uri.path) return null;
  return navigationItems.where((item) => item.path == from).firstOrNull;
}

NavigationItem navigationItemFor(String location) => navigationItems.firstWhere(
  (item) => location == item.path || location.startsWith('${item.path}/'),
  orElse: () => navigationItems.first,
);
