import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

import '../data/facility_api.dart';

/// Filteri po gradu i najvišoj cijeni termina, jedan pored drugog.
class FacilityDropdownFilters extends StatelessWidget {
  const FacilityDropdownFilters({
    super.key,
    required this.cities,
    required this.cityId,
    required this.maxPrice,
    required this.onCityChanged,
    required this.onMaxPriceChanged,
  });

  // Ponuđene granice cijene u KM; pokrivaju cijene terena od najjeftinijih do najskupljih.
  static const List<int> _maxPrices = [20, 30, 40, 50, 75, 100];

  final List<City> cities;
  final int? cityId;
  final int? maxPrice;
  final ValueChanged<int?> onCityChanged;
  final ValueChanged<int?> onMaxPriceChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: SrDropdownField<int?>(
            label: 'Grad',
            initialValue: cityId,
            items: [
              const DropdownMenuItem(child: Text('Svi gradovi')),
              for (final city in cities)
                DropdownMenuItem(value: city.id, child: Text(city.name)),
            ],
            onChanged: onCityChanged,
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: SrDropdownField<int?>(
            label: 'Cijena do',
            initialValue: maxPrice,
            items: [
              const DropdownMenuItem(child: Text('Sve cijene')),
              for (final price in _maxPrices)
                DropdownMenuItem(
                  value: price,
                  child: Text(PriceText.format(price)),
                ),
            ],
            onChanged: onMaxPriceChanged,
          ),
        ),
      ],
    );
  }
}

/// Izbor jednog sporta u vodoravnoj listi; `null` je "Svi sportovi".
class SportFilterChips extends StatelessWidget {
  const SportFilterChips({
    super.key,
    required this.sports,
    required this.sportId,
    required this.onChanged,
  });

  final List<Sport> sports;
  final int? sportId;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Row(
        spacing: AppSpacing.sm,
        children: [
          _chip(context, null, 'Svi sportovi'),
          for (final sport in sports) _chip(context, sport.id, sport.name),
        ],
      ),
    );
  }

  Widget _chip(BuildContext context, int? id, String label) {
    final colors = context.srColors;
    final selected = id == sportId;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onChanged(id),
      showCheckmark: false,
      color: WidgetStatePropertyAll(selected ? colors.primary : colors.surface),
      side: BorderSide(color: selected ? colors.primary : colors.border),
      shape: const StadiumBorder(),
      labelStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
        color: selected ? colors.onPrimary : colors.textPrimary,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}

/// Meni "Sortiraj: naziv" iznad liste.
class FacilitySortMenu extends StatelessWidget {
  const FacilitySortMenu({
    super.key,
    required this.sort,
    required this.onChanged,
  });

  final FacilitySort sort;
  final ValueChanged<FacilitySort> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.srColors;
    return PopupMenuButton<FacilitySort>(
      tooltip: 'Sortiranje',
      initialValue: sort,
      onSelected: onChanged,
      itemBuilder: (_) => [
        for (final option in FacilitySort.values)
          PopupMenuItem(value: option, child: Text(option.label)),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Sortiraj: ${sort.label}',
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: colors.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
            Icon(Icons.arrow_drop_down, color: colors.primary),
          ],
        ),
      ),
    );
  }
}
