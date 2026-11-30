import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vardiya_app/core/network/api_exception.dart';
import 'package:vardiya_app/core/network/json.dart';
import 'package:vardiya_app/core/widgets/widgets.dart';

import '../data/application_repository.dart';

// Hepsi autoDispose: başvuru ekranı her açılışta temiz başlar.

final applicationFormOptionsProvider = FutureProvider.autoDispose<ApplicationFormOptions>(
  (ref) => ref.watch(applicationRepositoryProvider).formOptions(),
);

final applicationDistrictsProvider = FutureProvider.autoDispose.family<List<Option<int>>, int>(
  (ref, cityId) => ref.watch(applicationRepositoryProvider).districts(cityId),
);

/// Ön doldurma için mevcut başvuru; hata olursa boş form (`null`).
final myApplicationProvider = FutureProvider.autoDispose<Json?>((ref) async {
  try {
    return await ref.watch(applicationRepositoryProvider).myApplication();
  } on ApiException {
    return null;
  }
});
