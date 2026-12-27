import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

import '../../../widgets/reference_dropdown.dart';
import '../../reference_data/data/reference_api.dart';
import '../../reference_data/presentation/reference_definitions.dart';
import '../data/admin_reservation_api.dart';
import 'reservation_term.dart';

/// Desni panel ekrana rezervacija: detalj, historija statusa, obavještenja i akcije.
///
/// Poslije akcije prikazuje detalj koji je vratio server i javlja ekranu ([onChanged]) da osvježi
/// tabelu. Kad akcija ne uspije (npr. rezervaciju je u međuvremenu završio Worker), poruka ostaje
/// ispod forme, a detalj i tabela se ponovo učitaju da pokažu stvarno stanje.
class ReservationDetailsPanel extends ConsumerStatefulWidget {
  const ReservationDetailsPanel({
    super.key,
    required this.reservationId,
    required this.cancellationReasons,
    required this.extraStatuses,
    required this.onBusyChanged,
    required this.onChanged,
  });

  final int reservationId;

  /// Aktivni razlozi otkazivanja.
  final List<LookupOption> cancellationReasons;

  /// Aktivni statusi koje je dodao administrator (npr. "Nije se pojavio"); `null` dok nisu učitani.
  final List<LookupOption>? extraStatuses;

  /// Zahtjev akcije je počeo ili završio; ekran tada zaključa izbor drugog reda.
  final ValueChanged<bool> onBusyChanged;
  final VoidCallback onChanged;

  @override
  ConsumerState<ReservationDetailsPanel> createState() =>
      _ReservationDetailsPanelState();
}

class _ReservationDetailsPanelState
    extends ConsumerState<ReservationDetailsPanel> {
  ReservationDetails? _details;
  String? _error;
  bool _busy = false;

  // Odgovor starijeg čitanja ne smije prepisati detalj koji je vratila akcija.
  int _requestId = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Ponovno učitavanje ne briše prikazani detalj, pa poruka greške forme ostaje vidljiva.
  Future<void> _load() async {
    final requestId = ++_requestId;
    setState(() => _error = null);
    try {
      final details = await ref
          .read(referenceApiProvider)
          .getById(
            AdminReservationApi.resource,
            widget.reservationId,
            ReservationDetails.fromJson,
          );
      if (!mounted || requestId != _requestId) return;
      setState(() => _details = details);
    } on ApiException catch (e) {
      if (!mounted || requestId != _requestId) return;
      setState(() => _error = e.message);
    }
  }

  void _setBusy(bool busy) {
    setState(() => _busy = busy);
    widget.onBusyChanged(busy);
  }

  void _changed(ReservationDetails details) {
    _requestId++;
    setState(() => _details = details);
    widget.onChanged();
  }

  void _failed() {
    _load();
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final details = _details;
    final error = _error;
    final Widget content;
    if (details == null && error != null) {
      content = ErrorState(message: error, onRetry: _load);
    } else if (details == null) {
      content = const Padding(
        padding: EdgeInsets.all(AppSpacing.xxl),
        child: Center(child: CircularProgressIndicator()),
      );
    } else {
      content = Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _header(context, details),
            FormErrorText(error),
            const SizedBox(height: AppSpacing.lg),
            ..._info(details),
            _SectionTitle('Historija statusa'),
            for (final entry in details.history) _HistoryItem(entry),
            _SectionTitle('Poslana obavještenja'),
            if (details.notifications.isEmpty)
              _MutedText('Nema poslanih obavještenja.')
            else
              for (final notification in details.notifications)
                _NotificationItem(notification),
            _SectionTitle('Otkazivanje'),
            _CancelForm(
              details: details,
              reasons: widget.cancellationReasons,
              onBusyChanged: _setBusy,
              onDone: _changed,
              onFailed: _failed,
            ),
            if (details.statusCode == ReservationStatus.completedCode) ...[
              _SectionTitle('Dodatni status'),
              _StatusForm(
                details: details,
                statuses: widget.extraStatuses,
                onBusyChanged: _setBusy,
                onDone: _changed,
                onFailed: _failed,
              ),
            ],
          ],
        ),
      );
    }
    return Card(clipBehavior: Clip.antiAlias, child: content);
  }

  Widget _header(BuildContext context, ReservationDetails details) => Row(
    children: [
      Expanded(
        child: Text(
          details.reservationNumber,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            color: context.srColors.textPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      StatusChip.colored(
        label: details.statusName,
        color: StatusColors.fromHex(details.statusColor),
      ),
      // Email zapisuje Worker trenutak poslije akcije, pa se ovdje učita bez novog izbora reda.
      IconButton(
        tooltip: 'Osvježi',
        icon: const Icon(Icons.refresh),
        onPressed: _busy ? null : _load,
      ),
    ],
  );

  List<Widget> _info(ReservationDetails details) => [
    _InfoRow(
      Icons.person_outline,
      'Korisnik',
      '${details.userFullName}\n${details.userEmail}',
    ),
    _InfoRow(
      Icons.stadium_outlined,
      'Objekat',
      '${details.sportsFacilityName}, ${details.cityName}',
    ),
    _InfoRow(
      Icons.sports_soccer_outlined,
      'Teren / sport',
      '${details.courtName} · ${details.sportName}',
    ),
    _InfoRow(
      Icons.schedule,
      'Termin',
      reservationTerm(details.startUtc, details.endUtc),
    ),
    _InfoRow(
      Icons.payments_outlined,
      'Cijena',
      PriceText.format(details.price),
    ),
    _InfoRow(Icons.notes_outlined, 'Napomena', details.note ?? '—'),
    _InfoRow(
      Icons.event_outlined,
      'Kreirana',
      DateFormatter.dateTime(details.createdAt),
    ),
  ];
}

class _InfoRow extends StatelessWidget {
  const _InfoRow(this.icon, this.label, this.value);

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.srColors;
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: colors.textSecondary),
          const SizedBox(width: AppSpacing.sm),
          Text(
            label,
            style: textTheme.bodyMedium?.copyWith(color: colors.textSecondary),
          ),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: textTheme.bodyMedium?.copyWith(
                color: colors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.xl, bottom: AppSpacing.sm),
    child: Text(
      title.toUpperCase(),
      style: Theme.of(context).textTheme.labelLarge?.copyWith(
        color: context.srColors.textSecondary,
        fontWeight: FontWeight.w700,
        letterSpacing: AppSpacing.labelLetterSpacing,
      ),
    ),
  );
}

class _MutedText extends StatelessWidget {
  const _MutedText(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: Theme.of(context).textTheme.bodyMedium
        ?.copyWith(color: context.srColors.textSecondary),
  );
}

/// Prelaz statusa: vrijeme i statusi, ko ga je napravio i razlog; lijeva linija u boji novog statusa.
class _HistoryItem extends StatelessWidget {
  const _HistoryItem(this.entry);

  final ReservationHistoryEntry entry;

  @override
  Widget build(BuildContext context) {
    final old = entry.oldStatusName;
    final changedBy = entry.changedByName;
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
                '${DateFormatter.dateTime(entry.changedAt)} — '
                '${old == null ? '' : '$old → '}${entry.newStatusName}',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: context.srColors.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              _MutedText(
                'Promijenio: ${entry.actorLabel}'
                '${changedBy == null ? '' : ' · $changedBy'}',
              ),
              if (reason != null) _MutedText('Razlog: $reason'),
            ],
          ),
        ),
      ),
    );
  }
}

class _NotificationItem extends StatelessWidget {
  const _NotificationItem(this.notification);

  final ReservationNotification notification;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.md),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${notification.typeLabel} · ${notification.statusLabel}',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: context.srColors.textPrimary,
            fontWeight: FontWeight.w600,
          ),
        ),
        _MutedText(
          '${notification.recipientEmail} · '
          '${DateFormatter.dateTime(notification.sentAt ?? notification.createdAt)}',
        ),
      ],
    ),
  );
}

/// Otkazivanje potvrđene predstojeće rezervacije uz razlog iz šifarnika (PR-5). Kad nije moguće,
/// dugme je onemogućeno, a ispod piše zašto.
class _CancelForm extends ConsumerStatefulWidget {
  const _CancelForm({
    required this.details,
    required this.reasons,
    required this.onBusyChanged,
    required this.onDone,
    required this.onFailed,
  });

  final ReservationDetails details;
  final List<LookupOption> reasons;
  final ValueChanged<bool> onBusyChanged;
  final ValueChanged<ReservationDetails> onDone;
  final VoidCallback onFailed;

  @override
  ConsumerState<_CancelForm> createState() => _CancelFormState();
}

class _CancelFormState extends ConsumerState<_CancelForm>
    with ApiFormState<_CancelForm> {
  // Razlozi dodani iz modala, dok ekran ne učita listu ponovo.
  List<LookupOption> _added = const [];
  int? _reasonId;

  List<LookupOption> get _options => [
    ...widget.reasons,
    ..._added.where((a) => !widget.reasons.any((r) => r.id == a.id)),
  ];

  /// Razlog zašto otkazivanje nije moguće, ili `null` kad jeste.
  String? get _disabledReason {
    final details = widget.details;
    if (details.statusCode != ReservationStatus.confirmedCode) {
      return 'Otkazati se može samo potvrđena predstojeća rezervacija.';
    }
    if (!details.startUtc.isAfter(DateTime.now().toUtc())) {
      return 'Termin je već počeo, pa se rezervacija ne može otkazati.';
    }
    return null;
  }

  Future<void> _submit() async {
    if (!(formKey.currentState?.validate() ?? false)) return;
    final details = widget.details;
    final confirmed = await showConfirmDialog(
      context,
      title: 'Otkazivanje rezervacije',
      message:
          'Rezervacija ${details.reservationNumber} '
          '(${reservationTerm(details.startUtc, details.endUtc)}, '
          '${details.userFullName}) bit će otkazana, a korisnik će dobiti '
          'email s razlogom.',
      confirmLabel: 'Otkaži rezervaciju',
      destructive: true,
    );
    if (!confirmed || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    late ReservationDetails cancelled;
    widget.onBusyChanged(true);
    final ok = await submit(() async {
      cancelled = await ref
          .read(adminReservationApiProvider)
          .cancel(details.id, _reasonId!);
    });
    if (!mounted) return;
    widget.onBusyChanged(false);
    if (!ok) {
      widget.onFailed();
      return;
    }
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          'Rezervacija ${cancelled.reservationNumber} je otkazana. '
          'Korisnik će dobiti email.',
        ),
      ),
    );
    setState(() => _reasonId = null);
    widget.onDone(cancelled);
  }

  @override
  Widget build(BuildContext context) {
    final disabledReason = _disabledReason;
    final colors = context.srColors;
    return Form(
      key: formKey,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (disabledReason == null)
            ReferenceDropdown(
              label: 'Razlog otkazivanja',
              options: _options,
              value: _reasonId,
              onChanged: (id) {
                clearServerError();
                setState(() => _reasonId = id);
              },
              requiredMessage: 'Razlog otkazivanja je obavezan.',
              definition: cancellationReasonsDefinition,
              onAdded: (reason) => setState(() {
                _added = [..._added, reason];
                _reasonId = reason.id;
              }),
              errorText: serverError('cancellationReasonId'),
            ),
          OutlinedButton(
            onPressed: disabledReason != null || busy ? null : _submit,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(AppSpacing.buttonHeight),
              foregroundColor: colors.danger,
              side: BorderSide(
                color: disabledReason == null ? colors.danger : colors.border,
              ),
            ),
            child: busy
                ? const SizedBox.square(
                    dimension: AppSpacing.lg,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Otkaži rezervaciju'),
          ),
          if (disabledReason != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.sm),
              child: _MutedText(disabledReason),
            ),
          FormErrorText(apiError?.message),
        ],
      ),
    );
  }
}

/// Dodatni status završene rezervacije (npr. "Nije se pojavio"), uz napomenu koja nije obavezna.
class _StatusForm extends ConsumerStatefulWidget {
  const _StatusForm({
    required this.details,
    required this.statuses,
    required this.onBusyChanged,
    required this.onDone,
    required this.onFailed,
  });

  final ReservationDetails details;
  final List<LookupOption>? statuses;
  final ValueChanged<bool> onBusyChanged;
  final ValueChanged<ReservationDetails> onDone;
  final VoidCallback onFailed;

  @override
  ConsumerState<_StatusForm> createState() => _StatusFormState();
}

class _StatusFormState extends ConsumerState<_StatusForm>
    with ApiFormState<_StatusForm> {
  // ReservationStatusChangeRequest.Note: najviše 500 znakova.
  static const int _maxNoteLength = 500;

  final _note = TextEditingController();
  int? _statusId;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(formKey.currentState?.validate() ?? false)) return;
    final details = widget.details;
    final statusName = widget.statuses!
        .firstWhere((status) => status.id == _statusId)
        .name;
    final confirmed = await showConfirmDialog(
      context,
      title: 'Dodatni status',
      message:
          'Rezervaciji ${details.reservationNumber} bit će dodijeljen status '
          '"$statusName". Status se poslije ne može promijeniti.',
      confirmLabel: 'Dodijeli status',
    );
    if (!confirmed || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    late ReservationDetails changed;
    widget.onBusyChanged(true);
    final ok = await submit(() async {
      changed = await ref
          .read(adminReservationApiProvider)
          .changeStatus(details.id, _statusId!, _note.text);
    });
    if (!mounted) return;
    widget.onBusyChanged(false);
    if (!ok) {
      widget.onFailed();
      return;
    }
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          'Rezervaciji ${changed.reservationNumber} je dodijeljen status '
          '${changed.statusName}.',
        ),
      ),
    );
    widget.onDone(changed);
  }

  @override
  Widget build(BuildContext context) {
    final statuses = widget.statuses;
    if (statuses == null) {
      return const _MutedText('Statusi još nisu učitani.');
    }
    if (statuses.isEmpty) {
      return const _MutedText(
        'Nema aktivnih dodatnih statusa. Dodajte ih u Ostali šifarnici → '
        'Statusi rezervacija.',
      );
    }
    return Form(
      key: formKey,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SrDropdownField<int>(
            label: 'Status',
            initialValue: _statusId,
            items: [
              for (final status in statuses)
                DropdownMenuItem(value: status.id, child: Text(status.name)),
            ],
            onChanged: (id) {
              clearServerError();
              setState(() => _statusId = id);
            },
            validator: Validators.requiredSelection('Status je obavezan.'),
            errorText: serverError('reservationStatusId'),
          ),
          const SizedBox(height: AppSpacing.lg),
          SrTextField(
            label: 'Napomena',
            hint: 'Npr. korisnik nije došao',
            helper: 'Nije obavezna. Najviše 500 znakova.',
            controller: _note,
            validator: Validators.statusNote,
            forceErrorText: serverError('note'),
            onChanged: clearServerError,
            inputFormatters: [LengthLimitingTextInputFormatter(_maxNoteLength)],
          ),
          FormErrorText(apiError?.message),
          const SizedBox(height: AppSpacing.lg),
          SubmitButton(
            label: 'Dodijeli status',
            busy: busy,
            onPressed: _submit,
          ),
        ],
      ),
    );
  }
}
