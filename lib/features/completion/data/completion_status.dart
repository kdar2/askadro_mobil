import 'package:vardiya_app/core/network/json.dart';

/// Onaysız kullanıcının bulunduğu aşama (`GET /api/profile/completion-status`).
enum CompletionStep {
  registerOnly('register_only'),
  applicationPending('application_pending'),
  applicationRejected('application_rejected'),
  workerProfileIncomplete('worker_profile_incomplete'),
  workerProfileComplete('worker_profile_complete');

  const CompletionStep(this.key);
  final String key;

  /// Bilinmeyen veya eksik değer → [registerOnly].
  static CompletionStep parse(Object? v) {
    final s = asString(v).trim().toLowerCase();
    return values.firstWhere((e) => e.key == s, orElse: () => registerOnly);
  }
}

class CompletionStatus {
  const CompletionStatus({
    required this.step,
    required this.title,
    required this.message,
    this.action,
    this.applicationId,
  });

  final CompletionStep step;

  /// Sunucu başlığı (boşsa ekranda yerel varsayılan kullanılır).
  final String? title;
  final String? message;

  /// Sunucunun önerdiği eylem anahtarı; istemci şu an `step`'e göre karar verir.
  final String? action;
  final int? applicationId;

  /// Yanıt `{status, data: {...}}` veya doğrudan kök olabilir.
  factory CompletionStatus.fromResponse(Object? body) {
    final j = unwrapMap(body);
    return CompletionStatus(
      step: CompletionStep.parse(j['step']),
      title: asStringOrNull(j['title']),
      message: asStringOrNull(j['message']),
      action: asStringOrNull(j['action']),
      applicationId: asIntOrNull(j['application_id']),
    );
  }
}
