import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vardiya_app/core/network/api_endpoints.dart';
import 'package:vardiya_app/core/providers.dart';

import '../data/completion_status.dart';

/// Profil tamamlama durumu. Yalnızca giriş yapmış kullanıcıda istek atar;
/// misafirde `null` döner. Oturum veya onay durumu değişince (çıkış, başka
/// kullanıcıyla giriş, onaylanma) kendiliğinden yeniden hesaplanır.
///
/// Başvuru gönderildikten sonra `ref.invalidate(completionStatusProvider)`.
final completionStatusProvider = FutureProvider.autoDispose<CompletionStatus?>((ref) async {
  // Onay durumu yalnızca değiştiğinde yeniden çekmek için izlenir.
  final (authenticated, _) = ref.watch(sessionProvider.select((s) => (s.isAuthenticated, s.isApproved)));
  if (!authenticated) return null;
  final body = await ref.read(apiClientProvider).get(Api.completionStatus);
  return CompletionStatus.fromResponse(body);
});
