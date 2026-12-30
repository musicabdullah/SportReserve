import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

import '../../../widgets/info_row.dart';
import '../../../widgets/paged_data_table.dart';
import '../../../widgets/paged_list_state.dart';
import '../../reference_data/data/reference_api.dart';
import '../../reservations/data/admin_reservation_api.dart';
import '../data/app_user.dart';
import '../data/user_api.dart';

/// Odabrani korisnik: podaci, broj rezervacija po statusu i historija rezervacija.
class UserDetailsView extends ConsumerStatefulWidget {
  const UserDetailsView({super.key, required this.userId, required this.image});

  final int userId;

  /// Slika koju je lista već učitala; bez nje stoje inicijali.
  final Uint8List? image;

  @override
  ConsumerState<UserDetailsView> createState() => _UserDetailsViewState();
}

class _UserDetailsViewState extends ConsumerState<UserDetailsView>
    with PagedListState<UserDetailsView, Reservation> {
  static const double _avatarSize = 64;

  AppUserDetails? _details;
  String? _detailsError;

  @override
  void initState() {
    super.initState();
    _loadDetails();
    load(1);
  }

  Future<void> _loadDetails() async {
    setState(() => _detailsError = null);
    try {
      final details = await ref
          .read(referenceApiProvider)
          .getById(UserApi.resource, widget.userId, AppUserDetails.fromJson);
      if (mounted) setState(() => _details = details);
    } on ApiException catch (e) {
      if (mounted) setState(() => _detailsError = e.message);
    }
  }

  @override
  Future<PagedResult<Reservation>> fetch(int page, int pageSize) => ref
      .read(referenceApiProvider)
      .search(
        AdminReservationApi.resource,
        Reservation.fromJson,
        page: page,
        pageSize: pageSize,
        filters: {'userId': '${widget.userId}'},
      );

  @override
  int idOf(Reservation row) => row.id;

  static final List<PagedColumn<Reservation>> _columns = [
    PagedColumn(
      'Broj',
      (reservation) => Text(
        reservation.reservationNumber,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    PagedColumn(
      'Termin',
      (reservation) =>
          Text(reservationTerm(reservation.startUtc, reservation.endUtc)),
    ),
    PagedColumn(
      'Objekat / teren',
      (reservation) =>
          Text('${reservation.sportsFacilityName} · ${reservation.courtName}'),
    ),
    PagedColumn(
      'Cijena',
      (reservation) => Text(PriceText.format(reservation.price)),
    ),
    PagedColumn(
      'Status',
      (reservation) => StatusChip.colored(
        label: reservation.statusName,
        color: StatusColors.fromHex(reservation.statusColor),
      ),
    ),
  ];

  Widget _title(String text) => Text(
    text,
    style: Theme.of(context).textTheme.titleMedium?.copyWith(
      color: context.srColors.textPrimary,
      fontWeight: FontWeight.w700,
    ),
  );

  Widget _detailsCard() {
    final details = _details;
    final error = _detailsError;
    if (error != null) return ErrorState(message: error, onRetry: _loadDetails);
    if (details == null) {
      return const Padding(
        padding: EdgeInsets.all(AppSpacing.xxl),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ProfileAvatar(
                firstName: details.firstName,
                lastName: details.lastName,
                image: widget.image,
                size: _avatarSize,
              ),
              const SizedBox(width: AppSpacing.lg),
              Expanded(child: _title(details.fullName)),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  children: [
                    InfoRow(
                      Icons.badge_outlined,
                      'Korisničko ime',
                      details.username,
                    ),
                    InfoRow(Icons.email_outlined, 'Email', details.email),
                    InfoRow(Icons.phone_outlined, 'Telefon', details.phone),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.xxl),
              Expanded(
                child: Column(
                  children: [
                    InfoRow(
                      Icons.location_city_outlined,
                      'Grad',
                      details.cityName ?? '—',
                    ),
                    InfoRow(
                      Icons.event_outlined,
                      'Registrovan',
                      DateFormatter.date(details.registeredAt),
                    ),
                    InfoRow(
                      Icons.verified_user_outlined,
                      'Račun',
                      details.isActive ? 'Aktivan' : 'Neaktivan',
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            'Rezervacije po statusu',
            style: TextStyle(color: context.srColors.textSecondary),
          ),
          const SizedBox(height: AppSpacing.sm),
          if (details.reservationCounts.isEmpty)
            const Text('Korisnik još nema rezervacija.')
          else
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final item in details.reservationCounts)
                  StatusChip.colored(
                    label: '${item.statusName}: ${item.count}',
                    color: StatusColors.fromHex(item.statusColor),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Card(child: _detailsCard()),
      const SizedBox(height: AppSpacing.xl),
      _title('Historija rezervacija'),
      const SizedBox(height: AppSpacing.md),
      PagedDataTable<Reservation>(
        columns: _columns,
        rows: rows,
        totalCount: result?.totalCount ?? 0,
        page: page,
        pageSize: PagedListState.pageSize,
        onPageChanged: changePage,
        loading: loading,
        errorMessage: error,
        onRetry: () => load(page),
        emptyMessage: 'Korisnik nema potvrđenih rezervacija.',
      ),
    ],
  );
}
