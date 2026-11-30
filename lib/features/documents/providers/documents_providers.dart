import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../data/document_models.dart';
import '../data/documents_repository.dart';

final documentsRepositoryProvider = Provider<DocumentsRepository>(
  (ref) => DocumentsRepository(ref.watch(apiClientProvider)),
);

final documentsProvider = FutureProvider.autoDispose<DocumentsData>((ref) {
  return ref.watch(documentsRepositoryProvider).fetch();
});
