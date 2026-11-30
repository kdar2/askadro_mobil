import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/attendance_models.dart';
import '../data/attendance_repository.dart';

/// Bugünkü atama durumu (QR ekranı açılınca, her giriş/çıkıştan sonra yenilenir).
final todayStatusProvider = FutureProvider.autoDispose<TodayStatus>(
  (ref) => ref.watch(attendanceRepositoryProvider).todayStatus(),
);
