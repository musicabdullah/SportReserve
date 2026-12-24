import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

import '../../../widgets/entity_form_dialog.dart';
import '../../../widgets/picker_fields.dart';
import '../../courts/data/court.dart';
import '../../reference_data/data/reference_api.dart';
import '../data/court_schedule.dart';
import '../data/local_time.dart';

/// Forma za novi interval rasporeda terena [court] ili izmjenu postojećeg ([schedule]).
/// Na uspjeh se zatvara i vraća sačuvani interval.
///
/// Preklapanje i minimalno trajanje provjerava backend (PR-9); greška stoji ispod polja.
class ScheduleFormDialog extends ConsumerStatefulWidget {
  const ScheduleFormDialog({
    super.key,
    required this.court,
    this.schedule,
    this.initialDay,
  });

  final Court court;
  final CourtSchedule? schedule;

  /// Dan nove stavke kad se dodaje iz kolone dana.
  final int? initialDay;

  @override
  ConsumerState<ScheduleFormDialog> createState() => _ScheduleFormDialogState();
}

class _ScheduleFormDialogState extends ConsumerState<ScheduleFormDialog>
    with ApiFormState<ScheduleFormDialog> {
  late int? _day = widget.schedule?.day ?? widget.initialDay;
  late TimeOfDay? _start = widget.schedule?.start;
  late TimeOfDay? _end = widget.schedule?.end;

  Future<void> _submit() async {
    final schedule = widget.schedule;
    final api = ref.read(referenceApiProvider);
    late CourtSchedule saved;
    final ok = await submit(() async {
      // Tijelo se gradi tek poslije validacije forme, kad su dan i vremena izabrani.
      final body = CourtSchedule.requestJson(
        courtId: widget.court.id,
        day: _day!,
        start: _start!,
        end: _end!,
      );
      saved = schedule == null
          ? await api.insert('court-schedules', body, CourtSchedule.fromJson)
          : await api.update(
              'court-schedules',
              schedule.id,
              body,
              CourtSchedule.fromJson,
            );
    });
    if (ok && mounted) Navigator.of(context).pop(saved);
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: AppSpacing.lg);
    final court = widget.court;

    return EntityFormDialog(
      title: widget.schedule == null
          ? 'Novi interval: ${court.name}'
          : 'Uredi interval: ${court.name}',
      child: Form(
        key: formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SrDropdownField<int>(
              label: 'Dan',
              initialValue: _day,
              items: [
                for (var day = 1; day <= 7; day++)
                  DropdownMenuItem(
                    value: day,
                    child: Text(CourtSchedule.dayName(day)),
                  ),
              ],
              onChanged: (day) {
                clearServerError();
                setState(() => _day = day);
              },
              validator: Validators.requiredSelection(
                'Dan u sedmici je obavezan.',
              ),
              errorText: serverError('dayOfWeek'),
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
                    initialTime: suggestedEnd(
                      _start,
                      widget.court.slotDurationMinutes,
                    ),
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
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Termin ovog terena traje ${court.slotDurationMinutes} min; '
              'interval mora trajati bar toliko i ne smije se preklapati s '
              'drugim intervalom istog dana.',
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: context.srColors.textSecondary),
            ),
            if (serverError('courtId') case final courtError?)
              FormErrorText(courtError),
            FormErrorText(apiError?.message),
            gap,
            SubmitButton(label: 'Sačuvaj', busy: busy, onPressed: _submit),
          ],
        ),
      ),
    );
  }
}
