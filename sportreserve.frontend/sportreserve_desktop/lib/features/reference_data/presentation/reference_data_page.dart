import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

import 'reference_definitions.dart';
import 'reference_list_page.dart';

/// "Ostali šifarnici": svaki šifarnik bez vlastite stavke menija je jedan tab.
class ReferenceDataPage extends StatelessWidget {
  const ReferenceDataPage({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.srColors;
    final tabs = [
      (
        surfaceTypesDefinition.tabTitle,
        ReferenceListPage(definition: surfaceTypesDefinition),
      ),
      (
        courtTypesDefinition.tabTitle,
        ReferenceListPage(definition: courtTypesDefinition),
      ),
      (
        reservationStatusesDefinition.tabTitle,
        ReferenceListPage(definition: reservationStatusesDefinition),
      ),
      (
        cancellationReasonsDefinition.tabTitle,
        ReferenceListPage(definition: cancellationReasonsDefinition),
      ),
      (
        blockReasonsDefinition.tabTitle,
        ReferenceListPage(definition: blockReasonsDefinition),
      ),
      (
        rolesDefinition.tabTitle,
        ReferenceListPage(definition: rolesDefinition),
      ),
    ];

    return DefaultTabController(
      length: tabs.length,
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
              tabs: [for (final (title, _) in tabs) Tab(text: title)],
            ),
          ),
          Expanded(
            child: TabBarView(children: [for (final (_, page) in tabs) page]),
          ),
        ],
      ),
    );
  }
}
