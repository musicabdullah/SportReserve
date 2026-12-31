import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

typedef Period = ({DateTime from, DateTime to});

/// Period posljednjeg uspješnog učitavanja dashboarda, da ostane isti i kad se administrator vrati s
/// drugog ekrana. Prijava i odjava ga brišu; bez njega važi tekući mjesec.
class DashboardPeriodNotifier extends Notifier<Period?> {
  @override
  Period? build() {
    ref.watch(authControllerProvider.select((auth) => auth.value != null));
    return null;
  }

  void remember(Period period) => state = period;
}

final dashboardPeriodProvider =
    NotifierProvider<DashboardPeriodNotifier, Period?>(
      DashboardPeriodNotifier.new,
    );
