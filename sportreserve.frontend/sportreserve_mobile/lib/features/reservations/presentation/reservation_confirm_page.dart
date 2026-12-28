import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

import '../../../route_paths.dart';
import '../data/reservation_api.dart';

/// Potvrda zadržanog termina (mockup 08) i prikaz uspjeha.
///
/// Zatvara se s porukom kad termin više nije zadržan, a bez poruke kad korisnik odustane.
class ReservationConfirmPage extends ConsumerStatefulWidget {
  const ReservationConfirmPage({super.key, required this.reservation});

  /// Rezervacija na čekanju, tek primljena s backenda.
  final ReservationDetails reservation;

  @override
  ConsumerState<ReservationConfirmPage> createState() =>
      _ReservationConfirmPageState();
}

class _ReservationConfirmPageState extends ConsumerState<ReservationConfirmPage>
    with ApiFormState<ReservationConfirmPage> {
  static const String _expiredMessage =
      'Vrijeme za potvrdu je isteklo. Izaberite termin ponovo.';
  static const String _notPendingMessage =
      'Rezervacija više nije na čekanju. Izaberite termin ponovo.';

  static const String _unknownMessage =
      'Nismo uspjeli provjeriti da li je rezervacija potvrđena. '
      'Provjerite email prije nego što izaberete novi termin.';

  final _note = TextEditingController();

  // Trajanje roka daje backend, a teče od prijema: pogrešan sat telefona ga ne mijenja.
  late final DateTime _deadline;
  Timer? _timer;
  bool _dialogOpen = false;

  /// Potvrda je poslana, a ne zna se da li je prošla: ni odgovor ni status nisu stigli.
  bool _outcomeUnknown = false;
  ReservationDetails? _confirmed;

  ReservationDetails get _reservation => widget.reservation;

  @override
  void initState() {
    super.initState();
    _deadline = DateTime.now().add(
      _reservation.holdExpiresUtc.difference(_reservation.createdAt),
    );
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _note.dispose();
    super.dispose();
  }

  // Računa se iz sata, a ne brojanjem otkucaja, jer tajmer stoji dok je aplikacija u pozadini.
  int get _secondsLeft {
    final left = _deadline.difference(DateTime.now()).inMilliseconds;
    return left <= 0 ? 0 : (left / 1000).ceil();
  }

  // Dok je dijalog otvoren pop bi zatvorio njega, a o započetom zahtjevu odlučuje backend.
  // Tada se istek provjeri na sljedećem otkucaju.
  void _tick() {
    if (_secondsLeft == 0 && !_dialogOpen && !busy) {
      _outcomeUnknown ? _resolveExpired() : _leave(_expiredMessage);
    } else {
      setState(() {});
    }
  }

  /// Rok je istekao, a potvrda je možda prošla: status se pročita prije nego što se javi istek.
  Future<void> _resolveExpired() async {
    String? message;
    final done = await submit(() async {
      final status = await _readStatus(ref.read(reservationApiProvider));
      message = status == null ? _unknownMessage : _expiredMessage;
    }, validate: false);
    if (done && mounted && _confirmed == null) _leave(message);
  }

  void _leave([String? message]) {
    _timer?.cancel();
    Navigator.of(context).pop(message);
  }

  void _showSuccess(ReservationDetails confirmed) {
    if (!mounted) return;
    _timer?.cancel();
    setState(() => _confirmed = confirmed);
  }

  Future<void> _confirm() async {
    if (busy || !formKey.currentState!.validate()) return;
    _dialogOpen = true;
    final accepted = await showConfirmDialog(
      context,
      title: 'Potvrda rezervacije',
      message:
          'Rezervisati ${_reservation.courtName}, '
          '${_reservation.sportsFacilityName}, '
          '${reservationTerm(_reservation.startUtc, _reservation.endUtc)}, '
          'po cijeni ${PriceText.format(_reservation.price)}?',
      confirmLabel: 'Potvrdi',
    );
    _dialogOpen = false;
    if (!accepted || !mounted) return;

    String? leaveMessage;
    await submit(() async {
      final api = ref.read(reservationApiProvider);
      try {
        _showSuccess(await api.confirm(_reservation.id, note: _note.text));
      } on ApiException catch (e) {
        if (e.statusCode == 401 || e.fieldErrors.isNotEmpty) rethrow;
        // Potvrda je mogla proći iako odgovor nije stigao, pa odlučuje stvarni status.
        final status = await _readStatus(api);
        if (_confirmed != null) return;
        _outcomeUnknown = status == null;
        if (e.statusCode == 409) {
          leaveMessage = e.message;
        } else if (status != null && status != ReservationStatus.pendingCode) {
          leaveMessage = _notPendingMessage;
        }
        rethrow;
      }
    });
    if (mounted && leaveMessage != null) _leave(leaveMessage);
  }

  /// "Odustani" i Back: oslobađa termin. I kad otkazivanje ne uspije ekran se zatvara, a termin
  /// oslobađa istek roka.
  Future<void> _abandon() async {
    if (busy) return;
    final done = await submit(() async {
      final api = ref.read(reservationApiProvider);
      try {
        await api.cancel(_reservation.id);
      } on ApiException catch (e) {
        if (e.statusCode == 401) rethrow;
        await _readStatus(api);
      }
    }, validate: false);
    if (done && mounted && _confirmed == null) _leave();
  }

  /// Trenutni status na backendu, ili `null` kad se ne može pročitati. Potvrđenu odmah prikaže.
  Future<String?> _readStatus(ReservationApi api) async {
    try {
      final current = await api.getById(_reservation.id);
      if (current.statusCode == ReservationStatus.confirmedCode) {
        _showSuccess(current);
      }
      return current.statusCode;
    } on ApiException catch (e) {
      if (e.statusCode == 401) rethrow;
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final confirmed = _confirmed;
    return PopScope(
      canPop: confirmed != null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _abandon();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            confirmed == null ? 'Potvrda rezervacije' : 'Rezervacija potvrđena',
          ),
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: SafeArea(
            top: false,
            child: confirmed == null
                ? _buildForm()
                : _SuccessView(reservation: confirmed),
          ),
        ),
      ),
    );
  }

  Widget _buildForm() {
    final colors = context.srColors;
    final textTheme = Theme.of(context).textTheme;
    final seconds = _secondsLeft;
    final countdown =
        '${'${seconds ~/ 60}'.padLeft(2, '0')}:'
        '${'${seconds % 60}'.padLeft(2, '0')}';
    return Form(
      key: formKey,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Provjerite podatke prije potvrde rezervacije.',
            style: textTheme.bodyLarge?.copyWith(color: colors.textSecondary),
          ),
          const SizedBox(height: AppSpacing.md),
          _SummaryCard(reservation: _reservation),
          const SizedBox(height: AppSpacing.md),
          Row(
            spacing: AppSpacing.sm,
            children: [
              Icon(Icons.timer_outlined, color: colors.textSecondary),
              Expanded(
                child: Text(
                  'Termin je zadržan još $countdown',
                  style: textTheme.bodyLarge?.copyWith(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          SrTextField(
            label: 'Napomena (opcionalno)',
            hint: 'npr. trebaju nam lopte i markeri',
            controller: _note,
            maxLines: 3,
            validator: Validators.statusNote,
            forceErrorText: serverError('note'),
            onChanged: clearServerError,
          ),
          const SizedBox(height: AppSpacing.lg),
          const _RulesCard(),
          FormErrorText(apiError?.message),
          const SizedBox(height: AppSpacing.lg),
          SubmitButton(
            label: 'Potvrdi rezervaciju',
            busy: busy,
            onPressed: _confirm,
          ),
          const SizedBox(height: AppSpacing.md),
          OutlinedButton(
            onPressed: busy ? null : _abandon,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(AppSpacing.buttonHeight),
            ),
            child: const Text('Odustani'),
          ),
        ],
      ),
    );
  }
}

/// Objekat, termin i cijena rezervacije, prije i poslije potvrde.
class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.reservation});

  final ReservationDetails reservation;

  @override
  Widget build(BuildContext context) {
    final colors = context.srColors;
    final textTheme = Theme.of(context).textTheme;
    final start = reservation.startUtc;
    final end = reservation.endUtc;
    final note = reservation.note;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Sažetak rezervacije',
              style: textTheme.titleLarge?.copyWith(
                color: colors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
            for (final (label, value) in [
              ('Objekat', reservation.sportsFacilityName),
              (
                'Adresa',
                '${reservation.sportsFacilityAddress}, ${reservation.cityName}',
              ),
              ('Teren', reservation.courtName),
              ('Sport', reservation.sportName),
              (
                'Datum',
                '${DateFormatter.weekday(start)}, ${DateFormatter.date(start)}',
              ),
              (
                'Vrijeme',
                '${reservationTime(start, end)} '
                    '(${end.difference(start).inMinutes} min)',
              ),
              if (note != null) ('Napomena', note),
            ])
              _SummaryRow(label: label, value: value),
            _SummaryRow(
              label: 'Cijena termina',
              value: PriceText.format(reservation.price),
              valueColor: colors.primary,
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.valueColor,
  });

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final colors = context.srColors;
    final style = Theme.of(context).textTheme.bodyLarge;
    return Column(
      children: [
        const Divider(height: AppSpacing.xl),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: style?.copyWith(color: colors.textSecondary)),
            const SizedBox(width: AppSpacing.lg),
            Expanded(
              child: Text(
                value,
                textAlign: TextAlign.end,
                style: style?.copyWith(
                  color: valueColor ?? colors.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _RulesCard extends StatelessWidget {
  const _RulesCard();

  @override
  Widget build(BuildContext context) {
    final colors = context.srColors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.warningContainer,
        border: Border.all(color: colors.onWarningContainer),
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Text.rich(
          const TextSpan(
            children: [
              TextSpan(
                text: 'Pravila: ',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              TextSpan(
                text:
                    'rezervaciju je moguće otkazati najkasnije 2 sata prije '
                    'početka termina. Navedena cijena je informativna – '
                    'aplikacija ne obrađuje plaćanje.',
              ),
            ],
          ),
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: colors.onWarningContainer),
        ),
      ),
    );
  }
}

class _SuccessView extends StatelessWidget {
  const _SuccessView({required this.reservation});

  final ReservationDetails reservation;

  @override
  Widget build(BuildContext context) {
    final colors = context.srColors;
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Icon(
          Icons.check_circle_outline,
          size: AppSpacing.iconLarge,
          color: colors.primary,
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          'Rezervacija ${reservation.reservationNumber} je potvrđena. '
          'Potvrdu šaljemo na ${reservation.userEmail}.',
          textAlign: TextAlign.center,
          style: textTheme.bodyLarge?.copyWith(color: colors.textPrimary),
        ),
        const SizedBox(height: AppSpacing.lg),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Broj rezervacije',
                        style: textTheme.bodyMedium?.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                      Text(
                        reservation.reservationNumber,
                        style: textTheme.titleLarge?.copyWith(
                          color: colors.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                StatusChip.colored(
                  label: reservation.statusName,
                  color: StatusColors.fromHex(reservation.statusColor),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        _SummaryCard(reservation: reservation),
        const SizedBox(height: AppSpacing.lg),
        FilledButton(
          onPressed: () => context.go(facilitiesPath),
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(AppSpacing.buttonHeight),
          ),
          child: const Text('Nazad na objekte'),
        ),
      ],
    );
  }
}
