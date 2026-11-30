import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/widgets.dart';
import '../data/finance_models.dart';

/// Eşit genişlikte sütunlu kart ızgarası (satır içi yükseklikler eşitlenir).
class TileGrid extends StatelessWidget {
  const TileGrid({super.key, required this.children, this.minTileWidth = 160, this.maxColumns = 4, this.spacing = 12});
  final List<Widget> children;
  final double minTileWidth;
  final int maxColumns;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(builder: (context, c) {
      var cols = ((c.maxWidth + spacing) / (minTileWidth + spacing)).floor().clamp(1, maxColumns);
      if (cols > children.length) cols = children.length;
      final rows = <Widget>[];
      for (var i = 0; i < children.length; i += cols) {
        final slice = children.sublist(i, (i + cols).clamp(0, children.length));
        rows.add(IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var k = 0; k < cols; k++) ...[
                if (k > 0) SizedBox(width: spacing),
                Expanded(child: k < slice.length ? slice[k] : const SizedBox.shrink()),
              ],
            ],
          ),
        ));
        if (i + cols < children.length) rows.add(SizedBox(height: spacing));
      }
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows);
    });
  }
}

/// Ay seçici (başlık kartı içinde): önceki / açılır seçim / sonraki.
class MonthSwitcher extends StatelessWidget {
  const MonthSwitcher({
    super.key,
    required this.month,
    required this.onPrevious,
    required this.onNext,
    required this.onPick,
    required this.loading,
  });

  final DateTime month;
  final VoidCallback onPrevious;
  final VoidCallback? onNext;
  final VoidCallback onPick;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton.filledTonal(
              tooltip: 'Önceki ay',
              onPressed: onPrevious,
              icon: const Icon(Icons.chevron_left_rounded),
            ),
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(AppRadius.md),
                onTap: onPick,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
                  child: Column(
                    children: [
                      Text('Dönem', style: TextStyle(fontSize: 12, color: context.palette.textMuted)),
                      const SizedBox(height: 2),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Flexible(
                            child: Text(
                              '${Fmt.months[month.month - 1]} ${month.year}',
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                            ),
                          ),
                          Icon(Icons.expand_more_rounded, color: primary),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            IconButton.filledTonal(
              tooltip: 'Sonraki ay',
              onPressed: onNext,
              icon: const Icon(Icons.chevron_right_rounded),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 3,
          child: loading
              ? ClipRRect(borderRadius: BorderRadius.circular(2), child: const LinearProgressIndicator())
              : null,
        ),
      ],
    );
  }
}

/// Ay/yıl seçim penceresi. Gelecek aylar kapalı.
Future<DateTime?> showMonthPicker(BuildContext context, {required DateTime selected, int yearsBack = 5}) {
  return showDialog<DateTime>(
    context: context,
    builder: (ctx) => _MonthPickerDialog(selected: selected, yearsBack: yearsBack),
  );
}

class _MonthPickerDialog extends StatefulWidget {
  const _MonthPickerDialog({required this.selected, required this.yearsBack});
  final DateTime selected;
  final int yearsBack;

  @override
  State<_MonthPickerDialog> createState() => _MonthPickerDialogState();
}

class _MonthPickerDialogState extends State<_MonthPickerDialog> {
  late int _year = widget.selected.year;
  final _now = DateTime.now();

  @override
  Widget build(BuildContext context) {
    final minYear = _now.year - widget.yearsBack;
    final primary = Theme.of(context).colorScheme.primary;
    return AlertDialog(
      title: Row(
        children: [
          IconButton(
            tooltip: 'Önceki yıl',
            onPressed: _year > minYear ? () => setState(() => _year--) : null,
            icon: const Icon(Icons.chevron_left_rounded),
          ),
          Expanded(child: Text('$_year', textAlign: TextAlign.center)),
          IconButton(
            tooltip: 'Sonraki yıl',
            onPressed: _year < _now.year ? () => setState(() => _year++) : null,
            icon: const Icon(Icons.chevron_right_rounded),
          ),
        ],
      ),
      content: SizedBox(
        width: 320,
        child: GridView.count(
          shrinkWrap: true,
          crossAxisCount: 3,
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 2.2,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            for (var m = 1; m <= 12; m++)
              Builder(builder: (context) {
                final future = _year > _now.year || (_year == _now.year && m > _now.month);
                final isSelected = _year == widget.selected.year && m == widget.selected.month;
                return Material(
                  color: isSelected ? primary : Colors.transparent,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    onTap: future ? null : () => Navigator.pop(context, DateTime(_year, m)),
                    child: Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        border: Border.all(color: isSelected ? primary : context.palette.border),
                      ),
                      child: Text(
                        Fmt.months[m - 1],
                        style: TextStyle(
                          fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                          color: isSelected
                              ? Colors.white
                              : (future ? context.palette.textDisabled : context.palette.text),
                        ),
                      ),
                    ),
                  ),
                );
              }),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Kapat')),
      ],
    );
  }
}

/// Günlük döküm: geniş alanda tablo, dar alanda liste.
class DailyBreakdownView extends StatelessWidget {
  const DailyBreakdownView({super.key, required this.entries, required this.showHours, required this.showEarnings});
  final List<DailyEntry> entries;
  final bool showHours;
  final bool showEarnings;

  String _date(DailyEntry e) => e.date == null ? e.rawDate : Fmt.date(e.date);

  @override
  Widget build(BuildContext context) {
    final totalHours = entries.fold<double>(0, (s, e) => s + e.hours);
    final totalEarnings = entries.fold<double>(0, (s, e) => s + e.earnings);
    final muted = context.palette.textMuted;

    return LayoutBuilder(builder: (context, c) {
      if (c.maxWidth >= 640) {
        return AppCard(
          padding: EdgeInsets.zero,
          child: SizedBox(
            width: double.infinity,
            child: DataTable(
              headingTextStyle: TextStyle(fontWeight: FontWeight.w700, color: muted, fontSize: 13),
              columns: [
                const DataColumn(label: Text('Tarih')),
                const DataColumn(label: Text('Gün')),
                if (showHours) const DataColumn(label: Text('Saat'), numeric: true),
                if (showEarnings) const DataColumn(label: Text('Kazanç'), numeric: true),
              ],
              rows: [
                for (final e in entries)
                  DataRow(cells: [
                    DataCell(Text(_date(e))),
                    DataCell(Text(e.date == null ? '-' : Fmt.dayName(e.date))),
                    if (showHours) DataCell(Text(Fmt.hours(e.hours))),
                    if (showEarnings) DataCell(Text(Fmt.money(e.earnings))),
                  ]),
                DataRow(cells: [
                  const DataCell(Text('Toplam', style: TextStyle(fontWeight: FontWeight.w700))),
                  DataCell(Text('${entries.length} gün', style: const TextStyle(fontWeight: FontWeight.w700))),
                  if (showHours) DataCell(Text(Fmt.hours(totalHours), style: const TextStyle(fontWeight: FontWeight.w700))),
                  if (showEarnings)
                    DataCell(Text(Fmt.money(totalEarnings), style: const TextStyle(fontWeight: FontWeight.w700))),
                ]),
              ],
            ),
          ),
        );
      }
      return AppCard(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          children: [
            for (var i = 0; i < entries.length; i++) ...[
              if (i > 0) const Divider(indent: 16, endIndent: 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_date(entries[i]), style: const TextStyle(fontWeight: FontWeight.w600)),
                          if (entries[i].date != null)
                            Text(Fmt.dayName(entries[i].date), style: TextStyle(fontSize: 12, color: muted)),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        if (showEarnings)
                          Text(Fmt.money(entries[i].earnings), style: const TextStyle(fontWeight: FontWeight.w700)),
                        if (showHours)
                          Text(Fmt.hours(entries[i].hours),
                              style: TextStyle(fontSize: showEarnings ? 12 : 14, color: showEarnings ? muted : null)),
                      ],
                    ),
                  ],
                ),
              ),
            ],
            const Divider(),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text('Toplam (${entries.length} gün)', style: const TextStyle(fontWeight: FontWeight.w700)),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      if (showEarnings)
                        Text(Fmt.money(totalEarnings), style: const TextStyle(fontWeight: FontWeight.w800)),
                      if (showHours) Text(Fmt.hours(totalHours), style: TextStyle(fontSize: 12, color: muted)),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    });
  }
}

/// Ödeme durumu → (etiket, renk). Bilinmeyen durum nötr renk + ham etiket.
(String, Color) paymentStatusStyle(Payment p) {
  final s = p.status.toLowerCase();
  // DOĞRULANMADI: eski uygulamada yalnızca varsayılan `pending` biliniyordu;
  // diğer değerler tahmindir. Sunucu `status_label` gönderirse o kullanılır.
  final (String? label, Color color) = switch (s) {
    'paid' || 'completed' || 'success' || 'done' => ('Ödendi', AppColors.success),
    'pending' || 'waiting' || 'processing' => ('Beklemede', AppColors.warning),
    'approved' => ('Onaylandı', AppColors.info),
    'partial' || 'partially_paid' => ('Kısmi ödendi', AppColors.accent),
    'cancelled' || 'canceled' => ('İptal edildi', AppColors.neutral),
    'rejected' || 'failed' => ('Başarısız', AppColors.error),
    _ => (null, AppColors.neutral),
  };
  return (p.statusLabel ?? label ?? (p.status.isEmpty ? 'Bilinmiyor' : p.status), color);
}

class PaymentTile extends StatelessWidget {
  const PaymentTile({super.key, required this.payment});
  final Payment payment;

  @override
  Widget build(BuildContext context) {
    final (label, color) = paymentStatusStyle(payment);
    final muted = context.palette.textMuted;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconBox(icon: Icons.payments_outlined, color: color, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  payment.description.isEmpty ? 'Ödeme' : payment.description,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                if (payment.jobTitle != null)
                  Text(payment.jobTitle!, style: TextStyle(fontSize: 12, color: muted)),
                const SizedBox(height: 2),
                Text(Fmt.date(payment.date), style: TextStyle(fontSize: 12, color: muted)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(Fmt.money(payment.amount), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              const SizedBox(height: 6),
              StatusBadge(label: label, color: color, dense: true),
            ],
          ),
        ],
      ),
    );
  }
}
