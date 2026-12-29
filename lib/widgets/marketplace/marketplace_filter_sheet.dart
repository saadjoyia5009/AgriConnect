import 'package:flutter/material.dart';
import '../../data/pakistan_cities.dart';
import '../../models/marketplace_query.dart';
import '../../providers/language_provider.dart';
import '../../utils/crop_amount.dart';
import 'marketplace_labels.dart';

Future<MarketplaceQuery?> showMarketplaceFilters(
  BuildContext context,
  MarketplaceQuery query,
  LanguageProvider lang,
) => showModalBottomSheet<MarketplaceQuery>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
  ),
  builder: (_) => Localizations.override(
    context: context,
    locale: lang.locale,
    child: Directionality(
      textDirection: lang.isUrdu ? TextDirection.rtl : TextDirection.ltr,
      child: MarketplaceFilterSheet(query: query, lang: lang),
    ),
  ),
);

class MarketplaceFilterSheet extends StatefulWidget {
  const MarketplaceFilterSheet({
    super.key,
    required this.query,
    required this.lang,
  });
  final MarketplaceQuery query;
  final LanguageProvider lang;
  @override
  State<MarketplaceFilterSheet> createState() => _MarketplaceFilterSheetState();
}

class _MarketplaceFilterSheetState extends State<MarketplaceFilterSheet> {
  final _form = GlobalKey<FormState>();
  late Map<String, String> _filters;
  late TextEditingController _min;
  late TextEditingController _max;
  String? _dateError;
  String t(String key) => marketText(widget.lang, key);

  @override
  void initState() {
    super.initState();
    _filters = Map.from(widget.query.filters);
    _min = TextEditingController(text: _filters['min_price']);
    _max = TextEditingController(text: _filters['max_price']);
  }

  @override
  void dispose() {
    _min.dispose();
    _max.dispose();
    super.dispose();
  }

  String iso(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  void quickDates(int days) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    setState(() {
      _dateError = null;
      _filters['harvest_from'] = iso(today);
      _filters['harvest_to'] = iso(
        DateTime(today.year, today.month, today.day + days - 1),
      );
    });
  }

  Future<void> pickDate(String key) async {
    final now = DateTime.now();
    final selected = await showDatePicker(
      context: context,
      initialDate: DateTime.tryParse(_filters[key] ?? '') ?? now,
      firstDate: DateTime(1900),
      lastDate: DateTime(2200),
      locale: widget.lang.locale,
    );
    if (!mounted || selected == null) return;
    setState(() {
      _filters[key] = iso(selected);
      _dateError = null;
    });
  }

  void apply() {
    final valid = _form.currentState!.validate();
    final from = _filters['harvest_from'];
    final to = _filters['harvest_to'];
    setState(
      () => _dateError = from != null && to != null && from.compareTo(to) > 0
          ? t('dateOrder')
          : null,
    );
    if (!valid || _dateError != null) return;
    _filters['min_price'] = _min.text.trim();
    _filters['max_price'] = _max.text.trim();
    Navigator.pop(context, widget.query.copyWith(filters: _filters));
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(t('filters'), style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 16),
              Text(t('category')),
              Wrap(
                spacing: 6,
                children: [
                  for (final category in [
                    'vegetables',
                    'fruits',
                    'grains',
                    'pulses',
                    'cotton',
                    'sugarcane',
                    'other',
                  ])
                    FilterChip(
                      label: Text(t(category)),
                      selected: _filters['category'] == category,
                      onSelected: (selected) => setState(() {
                        if (selected) {
                          _filters['category'] = category;
                        } else {
                          _filters.remove('category');
                        }
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                key: ValueKey(_filters['city']),
                initialValue: _filters['city'] ?? '',
                isExpanded: true,
                decoration: InputDecoration(labelText: t('city')),
                items: [
                  DropdownMenuItem(value: '', child: Text(t('allCities'))),
                  for (final city in PakistanCities.values)
                    DropdownMenuItem(value: city, child: Text(city)),
                ],
                onChanged: (value) => setState(() {
                  _filters['city'] = value ?? '';
                }),
              ),
              const SizedBox(height: 18),
              Text(t('price')),
              Text(t('units'), style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 8),
              for (final key in ['min_price', 'max_price'])
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: TextFormField(
                    key: ValueKey(key),
                    controller: key == 'min_price' ? _min : _max,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: t(key),
                      prefixText: 'PKR ',
                      errorMaxLines: 3,
                    ),
                    validator: (value) {
                      if ((value ?? '').trim().isEmpty) return null;
                      final amount = parseCropAmount(value!.trim());
                      if (amount == null) return t('priceInvalid');
                      final min = parseCropAmount(_min.text.trim());
                      if (key == 'max_price' && min != null && amount < min) {
                        return t('priceOrder');
                      }
                      return null;
                    },
                  ),
                ),
              const SizedBox(height: 8),
              Text(t('harvest')),
              Wrap(
                spacing: 6,
                children: [
                  ActionChip(
                    label: Text(t('today')),
                    onPressed: () => quickDates(1),
                  ),
                  ActionChip(
                    label: Text(t('week')),
                    onPressed: () => quickDates(7),
                  ),
                  ActionChip(
                    label: Text(t('month')),
                    onPressed: () => quickDates(30),
                  ),
                ],
              ),
              for (final key in ['harvest_from', 'harvest_to'])
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => pickDate(key),
                        icon: const Icon(Icons.calendar_today, size: 18),
                        label: Text('${t(key)}: ${_filters[key] ?? t('any')}'),
                      ),
                    ),
                    if (_filters.containsKey(key))
                      IconButton(
                        tooltip: t('reset'),
                        onPressed: () => setState(() {
                          _filters.remove(key);
                          _dateError = null;
                        }),
                        icon: const Icon(Icons.close),
                      ),
                  ],
                ),
              if (_dateError != null)
                Text(
                  _dateError!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              const SizedBox(height: 12),
              Text(t('min_rating')),
              Wrap(
                children: [
                  for (var star = 1; star <= 5; star++)
                    IconButton(
                      tooltip: '${t('min_rating')}: $star',
                      onPressed: () => setState(() {
                        if (_filters['min_rating'] == '$star') {
                          _filters.remove('min_rating');
                        } else {
                          _filters['min_rating'] = '$star';
                        }
                      }),
                      icon: Icon(
                        star <=
                                (double.tryParse(
                                      _filters['min_rating'] ?? '',
                                    ) ??
                                    0)
                            ? Icons.star_rounded
                            : Icons.star_border_rounded,
                        color: Colors.amber,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 12,
                children: [
                  OutlinedButton(
                    onPressed: () {
                      // Reset is explicit and immediate; dismissing otherwise keeps the draft unapplied.
                      Navigator.pop(
                        context,
                        widget.query.copyWith(filters: {}),
                      );
                    },
                    child: Text(t('reset')),
                  ),
                  FilledButton(onPressed: apply, child: Text(t('apply'))),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
