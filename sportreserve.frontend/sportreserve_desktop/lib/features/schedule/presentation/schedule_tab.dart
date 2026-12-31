import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

import '../../../widgets/reference_dropdown.dart';
import '../../courts/data/court.dart';
import '../../reference_data/data/reference_api.dart';
import '../data/court_schedule.dart';
import '../data/facility_courts.dart';
import '../data/local_time.dart';
import 'schedule_form_dialog.dart';

/// Tab "Raspored": izbor objekta i terena, pa sedmični pregled intervala po danima (pon–ned).
class ScheduleTab extends ConsumerStatefulWidget {
  const ScheduleTab({super.key});

  @override
  ConsumerState<ScheduleTab> createState() => _ScheduleTabState();
}

class _ScheduleTabState extends ConsumerState<ScheduleTab> {
  List<LookupOption> _facilities = const [];
  int? _facilityId;
  List<Court> _courts = const [];
  Court? _court;

  List<CourtSchedule>? _schedules;
  bool _loading = false;
  String? _error;

  // Brisanje u toku: kartice su onemogućene, pa dupli klik ne šalje dva zahtjeva.
  bool _busy = false;

  ReferenceApi get _api => ref.read(referenceApiProvider);

  @override
  void initState() {
    super.initState();
    _loadFacilities();
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _loadFacilities() async {
    try {
      final facilities = await loadLookup(_api, 'facilities');
      if (mounted) setState(() => _facilities = facilities);
    } on ApiException catch (e) {
      _showMessage(e.message);
    }
  }

  Future<void> _selectFacility(int? facilityId) async {
    setState(() {
      _facilityId = facilityId;
      _courts = const [];
      _court = null;
      _schedules = null;
      _error = null;
    });
    if (facilityId == null) return;
    try {
      final courts = await loadFacilityCourts(_api, facilityId);
      // Odgovor za objekat koji više nije izabran se odbacuje.
      if (mounted && _facilityId == facilityId) {
        setState(() => _courts = courts);
      }
    } on ApiException catch (e) {
      _showMessage(e.message);
    }
  }

  void _selectCourt(int? courtId) {
    final court = _courts.where((c) => c.id == courtId).firstOrNull;
    setState(() {
      _court = court;
      _schedules = null;
      _error = null;
    });
    if (court != null) _loadSchedules();
  }

  Future<void> _loadSchedules() async {
    final court = _court;
    if (court == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      // Teren ima nekoliko intervala; backend ih sortira od ponedjeljka.
      final page = await _api.search(
        'court-schedules',
        CourtSchedule.fromJson,
        page: 1,
        pageSize: lookupPageSize,
        filters: {'courtId': '${court.id}'},
      );
      if (!mounted || _court?.id != court.id) return;
      setState(() => _schedules = page.items);
    } on ApiException catch (e) {
      if (mounted && _court?.id == court.id) setState(() => _error = e.message);
    } finally {
      if (mounted && _court?.id == court.id) setState(() => _loading = false);
    }
  }

  Future<void> _openForm({CourtSchedule? schedule, int? day}) async {
    final court = _court;
    if (court == null) return;
    final messenger = ScaffoldMessenger.of(context);
    final saved = await showDialog<CourtSchedule>(
      context: context,
      builder: (_) =>
          ScheduleFormDialog(court: court, schedule: schedule, initialDay: day),
    );
    if (saved == null || !mounted) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          'Interval ${CourtSchedule.dayName(saved.day).toLowerCase()} '
          '${formatTimeRange(saved.start, saved.end)} je '
          '${schedule == null ? 'dodan' : 'izmijenjen'}.',
        ),
      ),
    );
    _loadSchedules();
  }

  Future<void> _delete(CourtSchedule schedule) async {
    final label =
        '${CourtSchedule.dayName(schedule.day).toLowerCase()} '
        '${formatTimeRange(schedule.start, schedule.end)}';
    final confirmed = await showConfirmDialog(
      context,
      title: 'Brisanje intervala',
      message:
          'Interval $label više neće nuditi termine. Postojeće rezervacije '
          'ostaju.',
      confirmLabel: 'Obriši',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await _api.delete('court-schedules', schedule.id);
      messenger.showSnackBar(
        SnackBar(content: Text('Interval $label je obrisan.')),
      );
      _loadSchedules();
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _selectors() => Card(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: SrDropdownField<int>(
              label: 'Objekat',
              initialValue: _facilityId,
              items: [
                for (final facility in _facilities)
                  DropdownMenuItem(
                    value: facility.id,
                    child: Text(facility.name),
                  ),
              ],
              onChanged: _selectFacility,
            ),
          ),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            // Novi ključ po objektu prazni izbor terena (dropdown čita početnu vrijednost jednom).
            child: SrDropdownField<int>(
              key: ValueKey('court-of-$_facilityId'),
              label: 'Teren',
              initialValue: _court?.id,
              items: [
                for (final court in _courts)
                  DropdownMenuItem(
                    value: court.id,
                    child: Text(courtLabel(court)),
                  ),
              ],
              onChanged: _selectCourt,
            ),
          ),
        ],
      ),
    ),
  );

  Widget _intervalTile(CourtSchedule schedule) {
    final colors = context.srColors;
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      decoration: BoxDecoration(
        color: colors.background,
        border: Border.all(color: colors.border),
        borderRadius: BorderRadius.circular(AppRadius.button),
      ),
      child: Row(
        children: [
          Expanded(
            child: Tooltip(
              message: 'Uredi interval',
              child: TextButton(
                onPressed: _busy ? null : () => _openForm(schedule: schedule),
                style:
                    TextButton.styleFrom(
                      foregroundColor: colors.textPrimary,
                      alignment: Alignment.centerLeft,
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                      ),
                    ).copyWith(
                      overlayColor: WidgetStatePropertyAll(colors.surface),
                    ),
                // Vrijeme ostaje u jednom redu; u uskom prozoru se smanji umjesto da se prelomi.
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    formatTimeRange(schedule.start, schedule.end),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Obriši interval',
            color: colors.danger,
            visualDensity: VisualDensity.compact,
            onPressed: _busy ? null : () => _delete(schedule),
            icon: const Icon(Icons.delete_outline),
          ),
        ],
      ),
    );
  }

  Widget _dayColumn(int day, List<CourtSchedule> schedules) {
    final colors = context.srColors;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              CourtSchedule.dayName(day),
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                color: colors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            if (schedules.isEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: Text(
                  'Neradni dan',
                  style: TextStyle(color: colors.textSecondary),
                ),
              ),
            for (final schedule in schedules) _intervalTile(schedule),
            TextButton.icon(
              onPressed: _busy ? null : () => _openForm(day: day),
              style: TextButton.styleFrom(foregroundColor: colors.primary)
                  .copyWith(
                    overlayColor: WidgetStatePropertyAll(colors.background),
                  ),
              icon: const Icon(Icons.add),
              label: const Text('Dodaj'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _week() {
    final court = _court;
    if (court == null) {
      return const EmptyState(
        icon: Icons.calendar_month_outlined,
        message: 'Izaberite objekat i teren da vidite raspored.',
      );
    }
    final error = _error;
    if (error != null) {
      return ErrorState(message: error, onRetry: _loadSchedules);
    }
    final schedules = _schedules;
    if (_loading || schedules == null) {
      return const Padding(
        padding: EdgeInsets.all(AppSpacing.xxl),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var day = 1; day <= 7; day++) ...[
          if (day > 1) const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: _dayColumn(day, [
              for (final schedule in schedules)
                if (schedule.day == day) schedule,
            ]),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final court = _court;
    final addButton = FilledButton.icon(
      onPressed: court == null || _busy ? null : () => _openForm(),
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, AppSpacing.buttonHeight),
      ),
      icon: const Icon(Icons.add),
      label: const Text('Novi interval'),
    );

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.xxl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Sedmični raspored',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: context.srColors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              court == null
                  ? Tooltip(
                      message: 'Prvo izaberite objekat i teren.',
                      child: addButton,
                    )
                  : addButton,
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          _selectors(),
          if (court != null) ...[
            const SizedBox(height: AppSpacing.lg),
            Text(
              'Termin terena ${court.name} traje ${court.slotDurationMinutes} '
              'min. Vremena su lokalno vrijeme objekta.',
              style: TextStyle(color: context.srColors.textSecondary),
            ),
          ],
          const SizedBox(height: AppSpacing.xl),
          _week(),
        ],
      ),
    );
  }
}
