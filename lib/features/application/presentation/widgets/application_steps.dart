import 'package:flutter/material.dart';
import 'package:vardiya_app/core/theme/app_colors.dart';
import 'package:vardiya_app/core/theme/app_theme.dart';
import 'package:vardiya_app/core/widgets/widgets.dart';

class StepInfo {
  const StepInfo(this.title, this.description, this.icon);
  final String title;
  final String description;
  final IconData icon;
}

/// Kart içinde başlıklı form bölümü.
class FormSection extends StatelessWidget {
  const FormSection({
    super.key,
    required this.title,
    required this.icon,
    required this.children,
    this.subtitle,
    this.trailing,
  });

  final String title;
  final String? subtitle;
  final IconData icon;
  final List<Widget> children;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(title: title, subtitle: subtitle, icon: icon, trailing: trailing),
          ...children,
        ],
      ),
    );
  }
}

/// Yeterli genişlikte iki alanı yan yana, dar ekranda alt alta dizer.
class ResponsivePair extends StatelessWidget {
  const ResponsivePair({super.key, required this.first, required this.second, this.breakpoint = 480});
  final Widget first;
  final Widget second;
  final double breakpoint;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) => c.maxWidth >= breakpoint
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: first),
                const SizedBox(width: 12),
                Expanded(child: second),
              ],
            )
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [first, second]),
    );
  }
}

/// Müsaitlik günü seçimi.
class DayTile extends StatelessWidget {
  const DayTile({super.key, required this.label, required this.selected, required this.onTap, this.error});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme.primary;
    final p = context.palette;
    final borderColor = error != null ? AppColors.error : (selected ? c : p.border);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Material(
            color: selected ? c.withValues(alpha: 0.08) : p.card,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.md),
              side: BorderSide(color: borderColor, width: selected ? 2 : 1),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(AppRadius.md),
              onTap: onTap,
              child: Semantics(
                checked: selected,
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: selected ? 13 : 14),
                  child: Row(
                    children: [
                      Icon(
                        selected ? Icons.check_circle_rounded : Icons.circle_outlined,
                        color: selected ? c : p.textMuted,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          label,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                            color: selected ? c : p.text,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(top: 4, left: 4),
              child: Text(error!, style: const TextStyle(fontSize: 12, color: AppColors.error)),
            ),
        ],
      ),
    );
  }
}

/// Telefon: üstte 4 parçalı ilerleme çubuğu ve aktif adım açıklaması.
class StepProgressBar extends StatelessWidget {
  const StepProgressBar({super.key, required this.total, required this.current, required this.info});
  final int total;
  final int current;
  final StepInfo info;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme.primary;
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            for (var i = 0; i < total; i++) ...[
              if (i > 0) const SizedBox(width: 6),
              Expanded(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  height: 5,
                  decoration: BoxDecoration(
                    color: i <= current ? c : p.border,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Icon(info.icon, size: 18, color: c),
            const SizedBox(width: 8),
            Expanded(
              child: Text(info.description, style: TextStyle(fontSize: 13, color: p.textMuted)),
            ),
          ],
        ),
      ],
    );
  }
}

/// Geniş ekran: solda dikey adım listesi. Yalnızca önceki adımlara tıklanabilir.
class VerticalStepList extends StatelessWidget {
  const VerticalStepList({super.key, required this.steps, required this.current, required this.onTap});
  final List<StepInfo> steps;
  final int current;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme.primary;
    final p = context.palette;
    return AppCard(
      padding: const EdgeInsets.all(8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < steps.length; i++)
            Material(
              color: i == current ? c.withValues(alpha: 0.08) : Colors.transparent,
              borderRadius: BorderRadius.circular(AppRadius.md),
              child: InkWell(
                borderRadius: BorderRadius.circular(AppRadius.md),
                onTap: i < current ? () => onTap(i) : null,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _Bullet(index: i, current: current),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              steps[i].title,
                              style: TextStyle(
                                fontWeight: i == current ? FontWeight.w700 : FontWeight.w600,
                                color: i == current ? c : (i < current ? p.text : p.textMuted),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(steps[i].description, style: TextStyle(fontSize: 12, color: p.textMuted)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Bullet extends StatelessWidget {
  const _Bullet({required this.index, required this.current});
  final int index;
  final int current;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme.primary;
    final p = context.palette;
    final done = index < current;
    final active = index == current;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      width: 28,
      height: 28,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: done || active ? c : Colors.transparent,
        border: Border.all(color: done || active ? c : p.border, width: 2),
      ),
      child: done
          ? const Icon(Icons.check_rounded, size: 16, color: Colors.white)
          : Text(
              '${index + 1}',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: active ? Colors.white : p.textMuted),
            ),
    );
  }
}
