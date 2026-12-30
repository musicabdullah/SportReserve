import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

import '../../../shell/navigation_items.dart';
import '../../../widgets/entity_form_dialog.dart';
import '../../../widgets/picker_fields.dart';
import '../../../widgets/reference_dropdown.dart';
import '../../courts/data/court.dart';
import '../../reference_data/data/reference_api.dart';
import '../../reference_data/presentation/reference_definitions.dart';
import '../data/court_block.dart';
import '../data/facility_courts.dart';
import '../data/local_time.dart';
import 'affected_reservations_dialog.dart';

/// Opcije forme blokade, učitane prije otvaranja forme (preduslov, upute §6).
class BlockFormOptions {
  const BlockFormOptions({
    required this.facilities,
    required this.reasons,
    this.facilityId,
    this.courts = const [],
    this.courtId,
  });

  /// Svi objekti (i neaktivni), kao u filteru.
  final List<LookupOption> facilities;

  /// Aktivni razlozi blokade; kod izmjene i trenutni razlog (`withCurrent`).
  final List<LookupOption> reasons;

  /// Početni izbor: objekat i teren iz filtera ili iz blokade koja se mijenja.
  final int? facilityId;
  final List<Court> courts;
  final int? courtId;
}

/// Forma za novu blokadu ili izmjenu postojeće ([block]). Na uspjeh se zatvara i vraća sačuvanu blokadu.
///
/// Blokada preko aktivne rezervacije (409) otvara listu pogođenih rezervacija; forma ostaje otvorena.
class BlockFormDialog extends ConsumerStatefulWidget {
  const BlockFormDialog({super.key, required this.options, this.block});

  final BlockFormOptions options;
  final CourtBlock? block;

  @override
  ConsumerState<BlockFormDialog> createState() => _BlockFormDialogState();
}

class _BlockFormDialogState extends ConsumerState<BlockFormDialog>
    with ApiFormState<BlockFormDialog> {
  // Datum se bira do godinu dana unaprijed; prošlost backend ionako odbija.
  static const int _maxDaysAhead = 365;

  late final CourtBlock? _block = widget.block;
  late final _facilityName = TextEditingController(
    text: _block?.sportsFacilityName,
  );
  late final _note = TextEditingController(text: _block?.note);

  late int? _facilityId = widget.options.facilityId;
  late List<Court> _courts = widget.options.courts;
  late int? _courtId = widget.options.courtId;
  bool _courtsLoaded = true;
  late List<LookupOption> _reasons = widget.options.reasons;
  late int? _reasonId = _block?.blockReasonId;
  late DateTime? _date = _block?.date;
  late TimeOfDay? _start = _block?.start;
  late TimeOfDay? _end = _block?.end;

  @override
  void dispose() {
    _facilityName.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _selectFacility(int? facilityId) async {
    clearServerError();
    setState(() {
      _facilityId = facilityId;
      _courts = const [];
      _courtId = null;
      _courtsLoaded = false;
    });
    if (facilityId == null) return;
    try {
      final courts = await loadFacilityCourts(
        ref.read(referenceApiProvider),
        facilityId,
      );
      if (mounted && _facilityId == facilityId) {
        setState(() {
          _courts = courts;
          _courtsLoaded = true;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => apiError = e);
    }
  }

  /// Objekat bez terena ne može imati blokadu, pa polje kaže šta prvo treba uraditi.
  String? get _noCourtsReason =>
      _facilityId != null && _courtsLoaded && _courts.isEmpty
      ? 'Objekat nema terena. Prvo mu dodajte teren.'
      : null;

  Future<void> _submit() async {
    final block = _block;
    final api = ref.read(referenceApiProvider);
    late CourtBlock saved;
    // Tijelo se gradi tek poslije validacije forme, kad su sva obavezna polja izabrana.
    late Map<String, Object?> body;
    final ok = await submit(() async {
      body = CourtBlock.requestJson(
        courtId: _courtId!,
        date: _date!,
        start: _start!,
        end: _end!,
        blockReasonId: _reasonId!,
        note: _note.text,
      );
      saved = block == null
          ? await api.insert('court-blocks', body, CourtBlock.fromJson)
          : await api.update(
              'court-blocks',
              block.id,
              body,
              CourtBlock.fromJson,
            );
    });
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop(saved);
      return;
    }

    final error = apiError;
    if (error == null ||
        error.statusCode != 409 ||
        error.reservations.isEmpty) {
      return;
    }
    final open = await showAffectedReservationsDialog(
      context,
      message: error.message,
      reservations: error.reservations,
    );
    if (!open || !mounted) return;
    final router = GoRouter.of(context);
    Navigator.of(context).pop();
    router.go(
      pathWithBack(
        reservationsPath,
        from: schedulePath,
        query: {
          'facilityId': '$_facilityId',
          'courtId': '${body['courtId']}',
          'date': body['date']! as String,
        },
      ),
    );
  }

  /// Objekat: kod izmjene samo prikaz (teren se mijenja unutar objekta), inače izbor.
  Widget _facilityField() {
    if (_block != null) {
      return SrTextField(
        label: 'Objekat',
        controller: _facilityName,
        enabled: false,
      );
    }
    return SrDropdownField<int>(
      label: 'Objekat',
      initialValue: _facilityId,
      items: [
        for (final facility in widget.options.facilities)
          DropdownMenuItem(value: facility.id, child: Text(facility.name)),
      ],
      onChanged: _selectFacility,
      validator: Validators.requiredSelection('Objekat je obavezan.'),
    );
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: AppSpacing.lg);
    final now = today();

    return EntityFormDialog(
      title: _block == null ? 'Nova blokada' : 'Uredi blokadu',
      child: Form(
        key: formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _facilityField(),
            gap,
            SrDropdownField<int>(
              key: ValueKey('court-of-$_facilityId'),
              label: 'Teren',
              initialValue: _courtId,
              items: [
                for (final court in _courts)
                  DropdownMenuItem(
                    value: court.id,
                    child: Text(courtLabel(court)),
                  ),
              ],
              onChanged: (id) {
                clearServerError();
                setState(() => _courtId = id);
              },
              validator: Validators.requiredSelection('Teren je obavezan.'),
              errorText: serverError('courtId') ?? _noCourtsReason,
            ),
            gap,
            DatePickerField(
              label: 'Datum',
              value: _date,
              firstDate: now,
              lastDate: now.add(const Duration(days: _maxDaysAhead)),
              onChanged: (date) {
                clearServerError();
                setState(() => _date = date);
              },
              validator: Validators.blockDate,
              errorText: serverError('date'),
            ),
            gap,
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TimePickerField(
                    label: 'Od',
                    value: _start,
                    onChanged: (time) {
                      clearServerError();
                      setState(() => _start = time);
                    },
                    validator: Validators.startTime,
                    errorText: serverError('startTime'),
                  ),
                ),
                const SizedBox(width: AppSpacing.lg),
                Expanded(
                  child: TimePickerField(
                    label: 'Do',
                    value: _end,
                    initialTime: suggestedEnd(_start, 60),
                    onChanged: (time) {
                      clearServerError();
                      setState(() => _end = time);
                    },
                    validator: Validators.endTime(() => _start),
                    errorText: serverError('endTime'),
                  ),
                ),
              ],
            ),
            gap,
            ReferenceDropdown(
              label: 'Razlog',
              options: _reasons,
              value: _reasonId,
              onChanged: (id) {
                clearServerError();
                setState(() => _reasonId = id);
              },
              requiredMessage: 'Razlog blokade je obavezan.',
              definition: blockReasonsDefinition,
              onAdded: (reason) => setState(() {
                _reasons = [..._reasons, reason];
                _reasonId = reason.id;
              }),
              errorText: serverError('blockReasonId'),
            ),
            gap,
            SrTextField(
              label: 'Napomena',
              hint: 'Npr. zamjena rasvjete',
              helper: 'Nije obavezna. Najviše 500 znakova.',
              controller: _note,
              validator: Validators.blockNote,
              forceErrorText: serverError('note'),
              onChanged: clearServerError,
              inputFormatters: [LengthLimitingTextInputFormatter(500)],
            ),
            FormErrorText(apiError?.message),
            gap,
            SubmitButton(label: 'Sačuvaj', busy: busy, onPressed: _submit),
          ],
        ),
      ),
    );
  }
}
