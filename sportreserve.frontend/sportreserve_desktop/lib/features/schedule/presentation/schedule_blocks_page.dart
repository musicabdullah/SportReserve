import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

import 'block_list_view.dart';
import 'schedule_tab.dart';

/// "Raspored i blokade" (prijava §4.1.7): sedmični raspored terena i blokade, svaki u svom tabu.
class ScheduleBlocksPage extends StatelessWidget {
  const ScheduleBlocksPage({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.srColors;
    return DefaultTabController(
      length: 2,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ColoredBox(
            color: colors.surface,
            child: TabBar(
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              labelColor: colors.primary,
              unselectedLabelColor: colors.textSecondary,
              indicatorColor: colors.primary,
              dividerColor: colors.border,
              overlayColor: WidgetStatePropertyAll(colors.background),
              tabs: const [
                Tab(text: 'Raspored'),
                Tab(text: 'Blokade'),
              ],
            ),
          ),
          const Expanded(
            child: TabBarView(children: [ScheduleTab(), BlockListView()]),
          ),
        ],
      ),
    );
  }
}
