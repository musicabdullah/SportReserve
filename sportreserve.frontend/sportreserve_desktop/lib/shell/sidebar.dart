import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

import 'navigation_items.dart';

class Sidebar extends StatelessWidget {
  const Sidebar({super.key, required this.selected});

  final NavigationItem selected;

  @override
  Widget build(BuildContext context) {
    final colors = context.srColors;
    final textTheme = Theme.of(context).textTheme;
    final children = <Widget>[];
    String? group;

    for (final item in navigationItems) {
      if (item.group != group) {
        group = item.group;
        children.add(
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.xl,
              AppSpacing.xl,
              AppSpacing.xl,
              AppSpacing.sm,
            ),
            child: Text(
              group.toUpperCase(),
              style: textTheme.labelMedium?.copyWith(
                color: colors.sidebarGroup,
                fontWeight: FontWeight.w700,
                letterSpacing: AppSpacing.labelLetterSpacing,
              ),
            ),
          ),
        );
      }
      children.add(_SidebarTile(item: item, isSelected: item == selected));
    }

    return SizedBox(
      width: AppSpacing.sidebarWidth,
      child: ColoredBox(
        color: colors.sidebar,
        child: ListView(
          padding: const EdgeInsets.only(bottom: AppSpacing.xl),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.xl,
                AppSpacing.xxl,
                AppSpacing.xl,
                AppSpacing.lg,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SrLogo(
                    height: AppSpacing.xxl,
                    variant: SrLogoVariant.white,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'SportReserve',
                    style: textTheme.headlineSmall?.copyWith(
                      color: colors.onSidebar,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    'ADMINISTRACIJA',
                    style: textTheme.titleSmall?.copyWith(
                      color: colors.primaryAccent,
                      fontWeight: FontWeight.w700,
                      letterSpacing: AppSpacing.labelLetterSpacing,
                    ),
                  ),
                ],
              ),
            ),
            ...children,
          ],
        ),
      ),
    );
  }
}

class _SidebarTile extends StatelessWidget {
  const _SidebarTile({required this.item, required this.isSelected});

  final NavigationItem item;
  final bool isSelected;

  @override
  Widget build(BuildContext context) {
    final colors = context.srColors;
    return Material(
      color: isSelected ? colors.primary : colors.sidebar,
      child: InkWell(
        onTap: () => context.go(item.path),
        hoverColor: colors.textPrimary,
        highlightColor: colors.textPrimary,
        focusColor: colors.textPrimary,
        splashFactory: NoSplash.splashFactory,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xl,
            vertical: AppSpacing.md,
          ),
          child: Row(
            children: [
              Icon(item.icon, color: colors.onSidebar),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  item.title,
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: colors.onSidebar,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w400,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
