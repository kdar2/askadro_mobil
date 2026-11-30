import 'package:flutter/material.dart';
import 'package:vardiya_app/core/theme/app_colors.dart';
import 'package:vardiya_app/core/theme/app_theme.dart';
import 'package:vardiya_app/core/widgets/widgets.dart';

import '../../providers/paged_state.dart';

/// Küçük bilgi etiketi (konum, çalışma şekli ...).
class TagChip extends StatelessWidget {
  const TagChip({super.key, required this.icon, required this.label, this.color});
  final IconData icon;
  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).colorScheme.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: c.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(AppRadius.sm)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: c),
          const SizedBox(width: 4),
          Flexible(
            child: Text(label,
                maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: c)),
          ),
        ],
      ),
    );
  }
}

/// "Yeni" rozeti.
class NewBadge extends StatelessWidget {
  const NewBadge({super.key});

  @override
  Widget build(BuildContext context) => const StatusBadge(label: 'Yeni', color: AppColors.success, dense: true);
}

/// Öğeleri [columns] sütunlu satırlara böler (değişken yükseklikli kartlar için).
class GridRows extends StatelessWidget {
  const GridRows({super.key, required this.children, required this.columns, this.spacing = 12});
  final List<Widget> children;
  final int columns;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    if (columns <= 1) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++) ...[if (i > 0) SizedBox(height: spacing), children[i]],
        ],
      );
    }
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i += columns) {
      if (rows.isNotEmpty) rows.add(SizedBox(height: spacing));
      rows.add(IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var c = 0; c < columns; c++) ...[
              if (c > 0) SizedBox(width: spacing),
              Expanded(child: i + c < children.length ? children[i + c] : const SizedBox.shrink()),
            ],
          ],
        ),
      ));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows);
  }
}

/// Sayfalı listelerin alt kısmı: yükleniyor / hata + tekrar / "Daha fazla yükle".
class PagedFooter extends StatelessWidget {
  const PagedFooter({super.key, required this.state, required this.onLoadMore, this.endText});
  final PagedState<Object?> state;
  final VoidCallback onLoadMore;
  final String? endText;

  @override
  Widget build(BuildContext context) {
    if (state.loadingMore) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 20),
        child: Center(child: SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 2.5))),
      );
    }
    if (state.loadMoreError != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(
          children: [
            Text(ErrorState.messageOf(state.loadMoreError!),
                textAlign: TextAlign.center, style: TextStyle(color: context.palette.textMuted, fontSize: 13)),
            const SizedBox(height: 8),
            SecondaryButton(label: 'Tekrar Dene', icon: Icons.refresh_rounded, onPressed: onLoadMore, expanded: false),
          ],
        ),
      );
    }
    if (state.hasMore) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Center(
          child: SecondaryButton(label: 'Daha fazla yükle', icon: Icons.expand_more_rounded, onPressed: onLoadMore, expanded: false),
        ),
      );
    }
    if (endText != null && state.items.isNotEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Center(child: Text(endText!, style: TextStyle(color: context.palette.textMuted, fontSize: 12))),
      );
    }
    return const SizedBox(height: 8);
  }
}

/// Seçilebilir filtre çipi (tek seçim; seçiliye tekrar basınca kalkar).
class ToggleChip extends StatelessWidget {
  const ToggleChip({super.key, required this.label, required this.selected, required this.onTap, this.icon});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme.primary;
    return FilterChip(
      label: Text(label),
      avatar: icon == null ? null : Icon(icon, size: 16, color: selected ? Colors.white : c),
      selected: selected,
      showCheckmark: false,
      onSelected: (_) => onTap(),
      selectedColor: c,
      backgroundColor: context.palette.card,
      labelStyle: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: selected ? Colors.white : context.palette.text,
      ),
      side: BorderSide(color: selected ? c : context.palette.border),
    );
  }
}
