import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

import '../../../widgets/picker_fields.dart';
import '../../../widgets/reference_dropdown.dart';
import '../../reference_data/data/reference_api.dart';
import '../../schedule/data/local_time.dart';
import '../data/report_api.dart';
import '../data/report_document.dart';
import '../data/report_output.dart';
import 'report_type_card.dart';

/// Modul izvještaja (mockup 04): lijevo izbor i parametri, desno pregled PDF-a koji se čuva i štampa.
class ReportsPage extends ConsumerStatefulWidget {
  const ReportsPage({super.key});

  @override
  ConsumerState<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends ConsumerState<ReportsPage> {
  // Period: pet godina unazad i unaprijed, kao na dashboardu.
  static const int _filterYears = 5;
  static const double _parametersWidth = 420;

  ReportType _type = ReportType.reservationsBySport;
  late DateTime _from;
  late DateTime _to;
  int? _cityId;
  List<LookupOption> _cityOptions = const [];

  // Izvještaj koji odgovara izabranim parametrima; bajtova nema kad je izvještaj prazan.
  ReportDocument? _document;
  Uint8List? _pdf;

  // Pravi se jednom po izvještaju, jer bi svako novo crtanje ekrana ponovo obradilo sve strane PDF-a.
  Widget? _pdfView;
  bool _loading = false;
  String? _error;

  // Čuvanje ili štampa u toku.
  bool _exporting = false;

  // Greška backenda za period (npr. duži od 366 dana); važi dok se parametri ne promijene.
  String? _serverPeriodError;

  // Odgovor za ranije parametre se odbacuje.
  int _requestId = 0;

  String? get _periodError =>
      Validators.periodEnd(() => _from)(_to) ?? _serverPeriodError;

  @override
  void initState() {
    super.initState();
    final now = today();
    _from = DateTime(now.year, now.month);
    _to = DateTime(now.year, now.month + 1, 0);
    _loadCities();
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  /// Nudi i neaktivne gradove, jer njihovi objekti i dalje imaju rezervacije.
  Future<void> _loadCities() async {
    try {
      final cities = await loadLookup(ref.read(referenceApiProvider), 'cities');
      if (mounted) setState(() => _cityOptions = cities);
    } on ApiException catch (e) {
      _showMessage(e.message);
    }
  }

  /// Izmjena parametra briše pregled, da se ne sačuva izvještaj koji ne odgovara izboru na ekranu.
  void _change(VoidCallback update) => setState(() {
    update();
    _requestId++;
    _document = null;
    _pdf = null;
    _pdfView = null;
    _loading = false;
    _error = null;
    _serverPeriodError = null;
  });

  Future<ReportDocument> _fetch() async {
    final api = ref.read(reportApiProvider);
    final cityName = _cityOptions
        .where((city) => city.id == _cityId)
        .firstOrNull
        ?.name;
    return switch (_type) {
      ReportType.reservationsBySport => ReportDocument.reservationsBySport(
        await api.reservationsBySport(_from, _to, _cityId),
        cityName: cityName,
      ),
      ReportType.valueByFacility => ReportDocument.valueByFacility(
        await api.valueByFacility(_from, _to, _cityId),
        cityName: cityName,
      ),
    };
  }

  Future<void> _load() async {
    if (_periodError != null) return;
    final requestId = ++_requestId;
    setState(() {
      _document = null;
      _pdf = null;
      _pdfView = null;
      _loading = true;
      _error = null;
    });
    final output = ref.read(reportOutputProvider);
    try {
      final document = await _fetch();
      final pdf = document.rows.isEmpty ? null : await output.build(document);
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _document = document;
        _pdf = pdf;
        _pdfView = pdf == null ? null : output.preview(pdf);
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted || requestId != _requestId) return;
      final periodError = e.fieldError('dateTo');
      setState(() {
        _loading = false;
        _serverPeriodError = periodError;
        _error = periodError == null ? e.message : null;
      });
    } on Exception {
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _loading = false;
        _error = 'Izvještaj nije moguće pripremiti. Pokušajte ponovo.';
      });
    }
  }

  /// [action] radi s dokumentom iz pregleda i vraća poruku uspjeha, ili `null` kad je nema.
  Future<void> _export(
    Future<String?> Function(ReportOutput output) action, {
    required String failure,
  }) async {
    setState(() => _exporting = true);
    try {
      final message = await action(ref.read(reportOutputProvider));
      if (message != null) _showMessage(message);
    } on Exception {
      _showMessage(failure);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<bool> _confirmReplace() async =>
      mounted &&
      await showConfirmDialog(
        context,
        title: 'Zamjena fajla',
        message: 'Fajl s tim imenom već postoji. Želite li ga zamijeniti?',
        confirmLabel: 'Zamijeni',
      );

  void _save(ReportDocument document, Uint8List pdf) => _export(
    (output) async =>
        await output.save(
          pdf,
          document.fileName,
          confirmReplace: _confirmReplace,
        )
        ? 'Izvještaj je sačuvan.'
        : null,
    failure:
        'Izvještaj nije sačuvan. Provjerite da fajl nije otvoren u drugom '
        'programu.',
  );

  void _print(ReportDocument document, Uint8List pdf) => _export((
    output,
  ) async {
    await output.printDocument(pdf, document.fileName);
    return null;
  }, failure: 'Štampanje nije uspjelo. Provjerite štampač i pokušajte ponovo.');

  Widget _parameters() {
    final now = today();
    final firstDate = DateTime(now.year - _filterYears);
    final lastDate = DateTime(now.year + _filterYears);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const FieldLabel('Vrsta izvještaja'),
            const SizedBox(height: AppSpacing.sm),
            for (final type in ReportType.values) ...[
              ReportTypeCard(
                type: type,
                selected: type == _type,
                onTap: () {
                  if (type != _type) _change(() => _type = type);
                },
              ),
              const SizedBox(height: AppSpacing.lg),
            ],
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: DatePickerField(
                    label: 'Datum od',
                    value: _from,
                    firstDate: firstDate,
                    lastDate: lastDate,
                    onChanged: (date) => _change(() => _from = date),
                  ),
                ),
                const SizedBox(width: AppSpacing.lg),
                Expanded(
                  child: DatePickerField(
                    label: 'Datum do',
                    value: _to,
                    firstDate: firstDate,
                    lastDate: lastDate,
                    errorText: _periodError,
                    onChanged: (date) => _change(() => _to = date),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            SrDropdownField<int>(
              label: 'Grad (opcionalno)',
              items: [
                const DropdownMenuItem(child: Text('Svi gradovi')),
                for (final city in _cityOptions)
                  DropdownMenuItem(value: city.id, child: Text(city.name)),
              ],
              onChanged: (id) => _change(() => _cityId = id),
            ),
            const SizedBox(height: AppSpacing.xl),
            OutlinedButton(
              onPressed: _loading || _periodError != null ? null : _load,
              child: const Text('Prikaži pregled'),
            ),
            const SizedBox(height: AppSpacing.md),
            _exportButtons(),
          ],
        ),
      ),
    );
  }

  Widget _exportButtons() {
    final document = _document;
    final pdf = _pdf;
    final isReady = document != null && pdf != null;
    final disabledReason = isReady
        ? null
        : document == null
        ? 'Prvo prikažite pregled izvještaja.'
        : 'Nema podataka za odabrane parametre.';
    Widget explained(Widget button) => Expanded(
      child: disabledReason == null
          ? button
          : Tooltip(message: disabledReason, child: button),
    );
    return Row(
      children: [
        explained(
          FilledButton.icon(
            onPressed: isReady && !_exporting
                ? () => _save(document, pdf)
                : null,
            icon: const Icon(Icons.download_outlined),
            label: const Text('Preuzmi PDF'),
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        explained(
          OutlinedButton.icon(
            onPressed: isReady && !_exporting
                ? () => _print(document, pdf)
                : null,
            icon: const Icon(Icons.print_outlined),
            label: const Text('Štampaj'),
          ),
        ),
      ],
    );
  }

  Widget _preview() {
    final error = _error;
    final document = _document;
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (error != null) return ErrorState(message: error, onRetry: _load);
    if (_pdfView case final view?) return view;
    return document == null
        ? const EmptyState(
            message:
                'Izaberite izvještaj i period, pa kliknite "Prikaži pregled".',
            icon: Icons.picture_as_pdf_outlined,
          )
        : EmptyState(message: document.type.emptyMessage);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.xxl),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: _parametersWidth,
            child: SingleChildScrollView(child: _parameters()),
          ),
          const SizedBox(width: AppSpacing.xl),
          Expanded(
            child: Card(
              color: context.srColors.neutralContainer,
              clipBehavior: Clip.antiAlias,
              child: _preview(),
            ),
          ),
        ],
      ),
    );
  }
}
