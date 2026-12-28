import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

import '../../facilities/data/facility_api.dart';
import '../../facilities/data/public_facility.dart';
import '../data/court_slot.dart';
import '../data/reservation_api.dart';
import 'date_strip.dart';
import 'reservation_confirm_page.dart';
import 'slot_grid.dart';

/// Slobodni termini objekta (mockup 07): teren, datum i termin, pa "Nastavi" zadrži termin.
class SlotsPage extends ConsumerStatefulWidget {
  const SlotsPage({super.key, required this.facilityId, this.courtId});

  // ReservationRules.MaxDaysAhead na backendu.
  static const int maxDaysAhead = 30;

  final int facilityId;

  /// Teren izabran na detaljima objekta; bez njega je izabran prvi.
  final int? courtId;

  @override
  ConsumerState<SlotsPage> createState() => _SlotsPageState();
}

class _SlotsPageState extends ConsumerState<SlotsPage> {
  // Dan se dodaje kroz konstruktor, a ne kao 24 sata, jer dan promjene sata nema 24 sata.
  late final List<DateTime> _dates = () {
    final now = DateTime.now();
    return [
      for (var i = 0; i <= SlotsPage.maxDaysAhead; i++)
        DateTime(now.year, now.month, now.day + i),
    ];
  }();
  late DateTime _date = _dates.first;

  PublicFacilityDetails? _facility;
  String? _facilityError;
  PublicCourt? _court;

  /// `null` dok se termini učitavaju.
  List<CourtSlot>? _slots;
  String? _slotsError;
  CourtSlot? _selected;

  /// Zašto termin nije zadržan ili potvrđen; stoji iznad dugmeta do sljedećeg izbora.
  String? _notice;
  bool _holding = false;

  // Odgovor starijeg zahtjeva se odbacuje, da ne prepiše termine novijeg izbora.
  int _requestId = 0;

  @override
  void initState() {
    super.initState();
    _loadFacility();
  }

  Future<void> _loadFacility() async {
    setState(() => _facilityError = null);
    try {
      final facility = await ref
          .read(facilityApiProvider)
          .getDetails(widget.facilityId);
      if (!mounted) return;
      setState(() {
        _facility = facility;
        _court = facility.courts.firstWhere(
          (court) => court.id == widget.courtId,
          orElse: () => facility.courts.first,
        );
      });
      await _loadSlots();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _facilityError = e.message);
    }
  }

  /// Učitava termine izabranog terena i dana. Stari izbor više ne važi, a [notice] objašnjava zašto.
  Future<void> _loadSlots({String? notice}) async {
    final requestId = ++_requestId;
    setState(() {
      _slots = null;
      _slotsError = null;
      _selected = null;
      _notice = notice;
    });
    try {
      final slots = await ref
          .read(reservationApiProvider)
          .getSlots(_court!.id, _date);
      if (!mounted || requestId != _requestId) return;
      setState(() => _slots = slots);
    } on ApiException catch (e) {
      if (!mounted || requestId != _requestId) return;
      setState(() => _slotsError = e.message);
    }
  }

  void _onCourtChanged(PublicCourt? court) {
    if (court == null || court == _court) return;
    _court = court;
    _loadSlots();
  }

  void _onDateChanged(DateTime date) {
    if (date == _date) return;
    _date = date;
    _loadSlots();
  }

  /// Zadržava izabrani termin i otvara potvrdu. Kad se potvrda zatvori, termini se osvježe.
  Future<void> _continue() async {
    final slot = _selected;
    if (slot == null || _holding) return;
    setState(() {
      _holding = true;
      _notice = null;
    });
    try {
      final reservation = await ref
          .read(reservationApiProvider)
          .hold(courtId: _court!.id, startUtc: slot.startUtc);
      if (!mounted) return;
      // Ekran prima cijelu rezervaciju, a go_router složen `extra` ne čuva, pa ne ide kroz rutu.
      final notice = await Navigator.of(context).push<String>(
        MaterialPageRoute(
          builder: (_) => ReservationConfirmPage(reservation: reservation),
        ),
      );
      if (mounted) await _loadSlots(notice: notice);
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.statusCode == 409) {
        await _loadSlots(notice: e.message);
      } else {
        setState(() => _notice = e.message);
      }
    } finally {
      if (mounted) setState(() => _holding = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final facility = _facility;
    final error = _facilityError;
    return Scaffold(
      appBar: AppBar(title: const Text('Slobodni termini')),
      body: facility != null
          // Izbor se ne mijenja dok se termin zadržava.
          ? IgnorePointer(ignoring: _holding, child: _buildContent(facility))
          : error != null
          ? ErrorState(message: error, onRetry: _loadFacility)
          : const Center(child: CircularProgressIndicator()),
      bottomNavigationBar: facility == null
          ? null
          : _BottomBar(
              slot: _selected,
              notice: _notice,
              busy: _holding,
              onContinue: _continue,
            ),
    );
  }

  Widget _buildContent(PublicFacilityDetails facility) {
    final colors = context.srColors;
    final textTheme = Theme.of(context).textTheme;
    const horizontal = EdgeInsets.symmetric(horizontal: AppSpacing.lg);
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
      children: [
        Padding(
          padding: horizontal,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                facility.name,
                style: textTheme.titleLarge?.copyWith(
                  color: colors.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                '${facility.cityName} · ${facility.address}',
                style: textTheme.bodyLarge?.copyWith(
                  color: colors.textSecondary,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              SrDropdownField<PublicCourt>(
                label: 'Teren',
                initialValue: _court,
                items: [
                  for (final court in facility.courts)
                    DropdownMenuItem(
                      value: court,
                      child: Text(
                        '${court.name} – ${court.sportName} '
                        '(${court.slotDurationMinutes} min)',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: _onCourtChanged,
              ),
              const SizedBox(height: AppSpacing.lg),
              FieldLabel('Datum · ${DateFormatter.monthYear(_date)}'),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        DateStrip(dates: _dates, selected: _date, onChanged: _onDateChanged),
        const SizedBox(height: AppSpacing.lg),
        const Padding(padding: horizontal, child: SlotLegend()),
        const SizedBox(height: AppSpacing.lg),
        Padding(padding: horizontal, child: _buildSlots()),
      ],
    );
  }

  Widget _buildSlots() {
    final slots = _slots;
    final error = _slotsError;
    if (error != null) return ErrorState(message: error, onRetry: _loadSlots);
    if (slots == null) {
      return const Padding(
        padding: EdgeInsets.all(AppSpacing.xl),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (slots.isEmpty) {
      return const EmptyState(
        icon: Icons.event_busy,
        message: 'Nema termina za izabrani dan. Izaberite drugi datum.',
      );
    }
    return SlotGrid(
      slots: slots,
      selected: _selected,
      onSelected: (slot) => setState(() {
        _selected = slot;
        _notice = null;
      }),
    );
  }
}

/// Donja traka: izabrani termin s cijenom, poruka i dugme "Nastavi".
class _BottomBar extends StatelessWidget {
  const _BottomBar({
    required this.slot,
    required this.notice,
    required this.busy,
    required this.onContinue,
  });

  static const double _buttonWidth = 112;

  final CourtSlot? slot;
  final String? notice;
  final bool busy;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    final colors = context.srColors;
    final textTheme = Theme.of(context).textTheme;
    final slot = this.slot;
    final notice = this.notice;
    final secondary = textTheme.bodyMedium?.copyWith(
      color: colors.textSecondary,
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(top: BorderSide(color: colors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (notice != null) ...[
                Text(
                  notice,
                  style: textTheme.bodyMedium?.copyWith(color: colors.danger),
                ),
                const SizedBox(height: AppSpacing.md),
              ],
              Row(
                children: [
                  Expanded(
                    child: slot == null
                        ? Text('Izaberite termin', style: secondary)
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${DateFormatter.weekdayShort(slot.startUtc)}, '
                                '${DateFormatter.date(slot.startUtc)} · '
                                '${reservationTime(slot.startUtc, slot.endUtc)}',
                                style: secondary,
                              ),
                              PriceText(
                                slot.price,
                                style: textTheme.titleLarge?.copyWith(
                                  color: colors.textPrimary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  SizedBox(
                    width: _buttonWidth,
                    child: SubmitButton(
                      label: 'Nastavi',
                      busy: busy,
                      onPressed: slot == null ? null : onContinue,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
