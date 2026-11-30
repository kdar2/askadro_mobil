import 'package:flutter/material.dart';
import 'package:vardiya_app/core/theme/app_theme.dart';
import 'package:vardiya_app/core/widgets/widgets.dart';

import '../../data/job_models.dart';
import '../../data/job_query.dart';
import 'common.dart';

/// Filtre alt sayfası. Seçimler geçici tutulur; "Uygula" ile yeni sorgu
/// döndürülür. Her bölümde seçiliye tekrar basınca seçim kalkar.
Future<JobQuery?> showJobFilterSheet(BuildContext context, {required JobQuery initial, required JobFilters filters}) {
  return showAppSheet<JobQuery>(
    context,
    title: 'Filtreler',
    builder: (ctx) => _FilterSheet(initial: initial, filters: filters),
  );
}

class _FilterSheet extends StatefulWidget {
  const _FilterSheet({required this.initial, required this.filters});
  final JobQuery initial;
  final JobFilters filters;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late JobQuery _q = widget.initial;

  @override
  Widget build(BuildContext context) {
    final f = widget.filters;
    final empty = f.jobTypes.isEmpty && f.experienceLevels.isEmpty && f.positions.isEmpty && f.offices.isEmpty && f.cities.isEmpty;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (empty)
                  const InfoBanner(message: 'Şu anda kullanılabilir filtre bulunmuyor.'),
                _Section<int>(
                  title: 'Çalışma Şekli',
                  icon: Icons.work_outline_rounded,
                  options: f.jobTypes,
                  selected: _q.jobType,
                  onChanged: (v) => setState(() => _q = _q.copyWith(jobType: v)),
                ),
                _Section<int>(
                  title: 'Deneyim Seviyesi',
                  icon: Icons.trending_up_rounded,
                  options: f.experienceLevels,
                  selected: _q.experienceLevel,
                  onChanged: (v) => setState(() => _q = _q.copyWith(experienceLevel: v)),
                ),
                _Section<String>(
                  title: 'Şehir',
                  icon: Icons.location_city_rounded,
                  options: [for (final c in f.cities) Option(c, c)],
                  selected: _q.city,
                  onChanged: (v) => setState(() => _q = _q.copyWith(city: v)),
                ),
                _Section<int>(
                  title: 'Pozisyon / Ünvan',
                  icon: Icons.badge_outlined,
                  options: f.positions,
                  selected: _q.titleId,
                  onChanged: (v) => setState(() => _q = _q.copyWith(titleId: v)),
                ),
                _Section<int>(
                  title: 'İş Yeri',
                  icon: Icons.apartment_rounded,
                  options: f.offices,
                  selected: _q.officeId,
                  onChanged: (v) => setState(() => _q = _q.copyWith(officeId: v)),
                ),
              ],
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          decoration: BoxDecoration(border: Border(top: BorderSide(color: context.palette.border))),
          child: SafeArea(
            top: false,
            child: Row(
              children: [
                Expanded(
                  child: SecondaryButton(
                    label: 'Temizle',
                    icon: Icons.filter_alt_off_rounded,
                    onPressed: _q.hasFilters ? () => setState(() => _q = _q.withoutFilters()) : null,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: PrimaryButton(
                    label: _q.filterCount > 0 ? 'Uygula (${_q.filterCount})' : 'Uygula',
                    icon: Icons.check_rounded,
                    onPressed: () => Navigator.pop(context, _q),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Section<T> extends StatefulWidget {
  const _Section({required this.title, required this.icon, required this.options, required this.selected, required this.onChanged});
  final String title;
  final IconData icon;
  final List<Option<T>> options;
  final T? selected;
  final ValueChanged<T?> onChanged;

  @override
  State<_Section<T>> createState() => _SectionState<T>();
}

class _SectionState<T> extends State<_Section<T>> {
  static const _collapsedCount = 12;
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final opts = widget.options;
    if (opts.isEmpty) return const SizedBox.shrink();
    final collapsible = opts.length > _collapsedCount;
    var visible = (!collapsible || _expanded) ? opts : opts.take(_collapsedCount).toList();
    // Seçili öğe kısaltılmış listede yoksa yine de göster.
    if (widget.selected != null && !visible.any((o) => o.value == widget.selected)) {
      final sel = opts.where((o) => o.value == widget.selected);
      visible = [...sel, ...visible];
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(title: widget.title, icon: widget.icon),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final o in visible)
                ToggleChip(
                  label: o.label,
                  selected: o.value == widget.selected,
                  onTap: () => widget.onChanged(o.value == widget.selected ? null : o.value),
                ),
            ],
          ),
          if (collapsible)
            TextButton.icon(
              onPressed: () => setState(() => _expanded = !_expanded),
              icon: Icon(_expanded ? Icons.expand_less_rounded : Icons.expand_more_rounded),
              label: Text(_expanded ? 'Daha az göster' : 'Tümünü göster (${opts.length})'),
            ),
        ],
      ),
    );
  }
}
