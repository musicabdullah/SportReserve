import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

import '../data/my_reservations_changes.dart';
import '../data/reservation_api.dart';
import 'reservation_cards.dart';

/// Detalji rezervacije (mockup 10): podaci, historija statusa i otkazivanje do roka.
class ReservationDetailsPage extends ConsumerStatefulWidget {
  const ReservationDetailsPage({super.key, required this.reservationId});

  final int reservationId;

  @override
  ConsumerState<ReservationDetailsPage> createState() =>
      _ReservationDetailsPageState();
}

class _ReservationDetailsPageState extends ConsumerState<ReservationDetailsPage>
    with ApiFormState<ReservationDetailsPage> {
  ReservationDetails? _reservation;
  String? _loadError;

  // Odgovor starijeg čitanja se odbacuje, da ne prepiše stanje poslije otkazivanja.
  int _requestId = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final requestId = ++_requestId;
    setState(() => _loadError = null);
    clearServerError();
    try {
      final reservation = await ref
          .read(reservationApiProvider)
          .getById(widget.reservationId);
      if (mounted && requestId == _requestId) _show(reservation);
    } on ApiException catch (e) {
      if (!mounted || requestId != _requestId) return;
      setState(() => _loadError = e.message);
    }
  }

  void _show(ReservationDetails reservation) {
    if (!mounted) return;
    _requestId++;
    setState(() {
      _reservation = reservation;
      _loadError = null;
    });
  }

  // Rok računa backend, a konačno i odlučuje; sat telefona samo unaprijed onemogući dugme.
  static bool _deadlinePassed(ReservationDetails reservation) =>
      DateTime.now().isAfter(reservation.cancellationDeadlineUtc);

  Future<void> _cancel(ReservationDetails reservation) async {
    if (busy) return;
    // Rok je mogao isteći dok je ekran bio otvoren.
    if (_deadlinePassed(reservation)) {
      setState(() {});
      return;
    }
    final api = ref.read(reservationApiProvider);
    final changes = ref.read(myReservationsChangesProvider.notifier);
    final messenger = ScaffoldMessenger.of(context);

    var reasons = const <ReferenceItem>[];
    final ready = await submit(() async {
      try {
        reasons = await api.getCancellationReasons();
      } on ApiException catch (e) {
        // Razlog nije obavezan, pa se bez liste razloga i dalje može otkazati.
        if (e.statusCode == 401) rethrow;
      }
    }, validate: false);
    if (!ready || !mounted) return;

    int? reasonId;
    final accepted = await showConfirmDialog(
      context,
      title: 'Otkazivanje rezervacije',
      message:
          'Otkazati rezervaciju ${reservation.reservationNumber} '
          '(${reservationTerm(reservation.startUtc, reservation.endUtc)}, '
          '${reservation.sportsFacilityName})? Termin će biti oslobođen.',
      confirmLabel: 'Otkaži rezervaciju',
      destructive: true,
      content: reasons.isEmpty
          ? null
          : SrDropdownField<int?>(
              label: 'Razlog (opcionalno)',
              items: [
                const DropdownMenuItem(child: Text('Bez razloga')),
                for (final reason in reasons)
                  DropdownMenuItem(value: reason.id, child: Text(reason.name)),
              ],
              onChanged: (id) => reasonId = id,
            ),
    );
    if (!accepted || !mounted) return;

    await submit(() async {
      ReservationDetails cancelled;
      try {
        cancelled = await api.cancel(reservation.id, reasonId: reasonId);
      } on ApiException catch (e) {
        if (e.statusCode == 401) rethrow;
        // Otkazivanje je moglo proći iako odgovor nije stigao, pa odlučuje stvarni status.
        final current = await _readCurrent(api);
        if (current?.statusCode != ReservationStatus.cancelledCode) {
          // Status je možda drugačiji nego u listi, ili se ne zna da li je otkazivanje prošlo.
          changes.notify();
          rethrow;
        }
        cancelled = current!;
      }
      // Lista i poruka se osvježe i kad je korisnik u međuvremenu napustio ekran.
      changes.notify();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Rezervacija ${cancelled.reservationNumber} je otkazana. '
            'Potvrdu šaljemo na ${cancelled.userEmail}.',
          ),
        ),
      );
      _show(cancelled);
    }, validate: false);
  }

  /// Stanje s backenda, odmah i prikazano, ili `null` kad se ne može pročitati.
  Future<ReservationDetails?> _readCurrent(ReservationApi api) async {
    try {
      final current = await api.getById(widget.reservationId);
      _show(current);
      return current;
    } on ApiException catch (e) {
      if (e.statusCode == 401) rethrow;
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final reservation = _reservation;
    final error = _loadError;
    return Scaffold(
      appBar: AppBar(title: const Text('Detalji rezervacije')),
      body: reservation != null
          ? RefreshIndicator(
              onRefresh: _load,
              child: _buildDetails(reservation),
            )
          : error != null
          ? ErrorState(message: error, onRetry: _load)
          : const Center(child: CircularProgressIndicator()),
    );
  }

  Widget _buildDetails(ReservationDetails reservation) {
    final start = reservation.startUtc;
    final note = reservation.note;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        ReservationNumberCard(reservation: reservation),
        const SizedBox(height: AppSpacing.md),
        ReservationInfoCard(
          rows: [
            ReservationInfoRow(
              label: 'Objekat',
              value: reservation.sportsFacilityName,
            ),
            ReservationInfoRow(
              label: 'Adresa',
              value:
                  '${reservation.sportsFacilityAddress}, '
                  '${reservation.cityName}',
            ),
            ReservationInfoRow(
              label: 'Teren / sport',
              value: '${reservation.courtName} · ${reservation.sportName}',
            ),
            ReservationInfoRow(
              label: 'Datum',
              value:
                  '${DateFormatter.weekday(start)}, '
                  '${DateFormatter.date(start)}',
            ),
            ReservationInfoRow(
              label: 'Vrijeme',
              value: reservationTime(start, reservation.endUtc),
            ),
            ReservationInfoRow(
              label: 'Cijena',
              value: PriceText.format(reservation.price),
            ),
            ReservationInfoRow(
              label: 'Kreirana',
              value: _dateAtTime(reservation.createdAt),
            ),
            if (note != null)
              ReservationInfoRow(label: 'Napomena', value: note),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        const FieldLabel('Historija statusa'),
        const SizedBox(height: AppSpacing.sm),
        for (final entry in reservation.history) _HistoryItem(entry),
        if (reservation.statusCode == ReservationStatus.confirmedCode)
          ..._buildCancellation(reservation),
        FormErrorText(
          serverError('cancellationReasonId') ??
              apiError?.message ??
              _loadError,
        ),
        const SafeArea(top: false, child: SizedBox.shrink()),
      ],
    );
  }

  List<Widget> _buildCancellation(ReservationDetails reservation) {
    final colors = context.srColors;
    final passed = _deadlinePassed(reservation);
    return [
      const SizedBox(height: AppSpacing.sm),
      DecoratedBox(
        decoration: BoxDecoration(
          color: colors.neutralContainer,
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Text(
            _deadlineText(reservation.cancellationDeadlineUtc, passed: passed),
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: colors.textPrimary),
          ),
        ),
      ),
      const SizedBox(height: AppSpacing.lg),
      OutlinedButton(
        onPressed: passed || busy ? null : () => _cancel(reservation),
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(AppSpacing.buttonHeight),
          foregroundColor: colors.danger,
          side: BorderSide(color: passed ? colors.border : colors.danger),
        ),
        child: busy
            ? const SizedBox.square(
                dimension: AppSpacing.lg,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Text('Otkaži rezervaciju'),
      ),
    ];
  }

  static String _deadlineText(DateTime deadline, {required bool passed}) {
    if (!passed) return 'Otkazivanje je moguće do ${_dateAtTime(deadline)}.';
    final today =
        DateFormatter.date(deadline) == DateFormatter.date(DateTime.now());
    return 'Rok za otkazivanje je istekao '
        '${today ? 'u ${DateFormatter.time(deadline)}' : _dateAtTime(deadline)}.';
  }

  static String _dateAtTime(DateTime value) =>
      '${DateFormatter.date(value)} u ${DateFormatter.time(value)}';
}

/// Prelaz statusa: novi status, vrijeme, ko ga je napravio i razlog. Prikazuje se samo uloga,
/// da korisnik ne vidi ime administratora.
class _HistoryItem extends StatelessWidget {
  const _HistoryItem(this.entry);

  final ReservationHistoryEntry entry;

  @override
  Widget build(BuildContext context) {
    final colors = context.srColors;
    final textTheme = Theme.of(context).textTheme;
    final secondary = textTheme.bodyMedium?.copyWith(
      color: colors.textSecondary,
    );
    final reason = entry.reason;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            left: BorderSide(
              color: StatusColors.fromHex(entry.newStatusColor),
              width: AppSpacing.xs,
            ),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.only(left: AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                entry.newStatusName,
                style: textTheme.bodyLarge?.copyWith(
                  color: colors.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                '${DateFormatter.dateTime(entry.changedAt)} · '
                '${entry.actorLabel}',
                style: secondary,
              ),
              if (reason != null) Text('Razlog: $reason', style: secondary),
            ],
          ),
        ),
      ),
    );
  }
}
