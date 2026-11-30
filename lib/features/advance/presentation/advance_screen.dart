import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/paginated.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/widgets.dart';
import '../data/advance_models.dart';
import '../providers/advance_providers.dart';
import 'advance_request_sheet.dart';
import 'advance_widgets.dart';

/// Avans: uygunluk durumu, bekleyen talep, talep formu ve sayfalı geçmiş.
class AdvanceScreen extends ConsumerStatefulWidget {
  const AdvanceScreen({super.key});

  @override
  ConsumerState<AdvanceScreen> createState() => _AdvanceScreenState();
}

class _AdvanceScreenState extends ConsumerState<AdvanceScreen> {
  final _scroll = ScrollController();
  bool _loadingMore = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    if (_scroll.position.extentAfter < 300) _loadMore();
  }

  Future<void> _loadMore() async {
    final page = ref.read(advanceHistoryProvider).value;
    if (_loadingMore || page == null || !page.hasMore) return;
    setState(() => _loadingMore = true);
    try {
      await ref.read(advanceHistoryProvider.notifier).loadMore();
    } catch (e) {
      if (mounted) showSnack(context, e, type: SnackType.error);
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  Future<void> _refresh() async {
    try {
      await Future.wait([
        ref.refresh(advanceStatusProvider.future),
        ref.refresh(advanceHistoryProvider.future),
      ]);
    } catch (_) {
      // Hatalar ilgili bölümlerde gösterilir.
    }
  }

  Future<void> _openForm({bool completingPending = false}) async {
    final sent = await showAdvanceRequestSheet(context, completingPending: completingPending);
    if (!sent || !mounted) return;
    showSnack(context, 'Avans talebiniz gönderildi.', type: SnackType.success);
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(advanceStatusProvider);
    final history = ref.watch(advanceHistoryProvider);

    return AppPage(
      title: 'Avans',
      subtitle: 'Avans talebi oluşturun ve takip edin',
      scrollController: _scroll,
      actions: [
        if (context.isWide) HeaderIconButton(icon: Icons.refresh_rounded, tooltip: 'Yenile', onPressed: _refresh),
      ],
      header: _StatusHeader(
        status: status,
        onRetry: () => ref.invalidate(advanceStatusProvider),
        onRequest: (pending) => _openForm(completingPending: pending),
      ),
      onRefresh: _refresh,
      children: [
        const SectionHeader(title: 'Avans süreci', icon: Icons.route_outlined),
        const AppCard(child: AdvanceFlowIndicator()),
        const SizedBox(height: 16),
        const SectionHeader(title: 'Talep Geçmişi', icon: Icons.history_rounded),
        AsyncValueView<Paginated<AdvanceRequest>>(
          value: history,
          onRetry: () => ref.invalidate(advanceHistoryProvider),
          data: (page) {
            if (page.items.isEmpty) {
              return const EmptyState(
                icon: Icons.history_rounded,
                title: 'Henüz talep yok',
                message: 'Avans talepleriniz burada görünecek.',
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final r in page.items) ...[
                  AdvanceRequestCard(request: r),
                  const SizedBox(height: 12),
                ],
                if (page.hasMore)
                  Center(
                    child: _loadingMore
                        ? const Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator())
                        : TextButton.icon(
                            onPressed: _loadMore,
                            icon: const Icon(Icons.expand_more_rounded),
                            label: const Text('Daha fazla göster'),
                          ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _StatusHeader extends StatelessWidget {
  const _StatusHeader({required this.status, required this.onRetry, required this.onRequest});
  final AsyncValue<AdvanceStatus> status;
  final VoidCallback onRetry;
  final void Function(bool completingPending) onRequest;

  @override
  Widget build(BuildContext context) {
    final muted = context.palette.textMuted;
    final s = status.value;

    final Widget body;
    if (s == null && status.hasError) {
      body = Column(
        children: [
          InfoBanner(
            color: AppColors.error,
            icon: Icons.error_outline_rounded,
            message: ErrorState.messageOf(status.error!),
          ),
          const SizedBox(height: 10),
          SecondaryButton(label: 'Tekrar dene', icon: Icons.refresh_rounded, onPressed: onRetry),
        ],
      );
    } else if (s == null) {
      body = Column(
        children: [
          Text('Avans durumunuz kontrol ediliyor…', textAlign: TextAlign.center, style: TextStyle(color: muted)),
          const SizedBox(height: 12),
          const LinearProgressIndicator(),
        ],
      );
    } else {
      final pending = s.pending;
      final pendingWorker = pending?.isPendingWorker ?? false;
      final canAct = s.canRequest || pendingWorker;
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            s.message.isNotEmpty
                ? s.message
                : (s.canRequest ? 'Yeni bir avans talebi oluşturabilirsiniz.' : 'Şu anda yeni avans talebi oluşturamazsınız.'),
            textAlign: TextAlign.center,
            style: TextStyle(color: muted, fontSize: 13, height: 1.4),
          ),
          if (pending != null) ...[
            const SizedBox(height: 14),
            PendingRequestBox(request: pending),
          ],
          if (canAct) ...[
            const SizedBox(height: 14),
            PrimaryButton(
              label: pendingWorker ? 'Formu Doldur' : 'Yeni Talep Oluştur',
              icon: pendingWorker ? Icons.edit_rounded : Icons.add_rounded,
              onPressed: () => onRequest(pendingWorker),
            ),
          ],
          if (status.isLoading) ...[
            const SizedBox(height: 10),
            const LinearProgressIndicator(),
          ],
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 60,
            height: 60,
            decoration: const BoxDecoration(shape: BoxShape.circle, gradient: AppColors.accentGradient),
            child: const Icon(Icons.account_balance_wallet_rounded, color: Colors.white, size: 30),
          ),
        ),
        const SizedBox(height: 10),
        const Text('Avans Talep Et', textAlign: TextAlign.center, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        body,
      ],
    );
  }
}
