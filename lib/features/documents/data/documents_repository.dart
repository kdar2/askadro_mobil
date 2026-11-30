import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import 'document_models.dart';

/// Evrak uçları.
class DocumentsRepository {
  DocumentsRepository(this._api);
  final ApiClient _api;

  /// İstemci tarafı boyut sınırı (eski uygulamayla aynı).
  static const maxBytes = 5 * 1024 * 1024;
  static const allowedExtensions = ['pdf', 'jpg', 'jpeg', 'png'];

  Future<DocumentsData> fetch() async => DocumentsData.fromResponse(await _api.get(Api.documents));

  /// `POST /documents/{tip}` multipart, tek alan `file`. Yüklü belgenin
  /// üzerine yazmak (değiştirme) için de aynı uç kullanılır.
  /// DOĞRULANMADI: değiştirmenin aynı uçla yapıldığı (eski uygulamada arayüz yoktu).
  Future<void> upload(String type, UploadFile file, {void Function(int, int)? onProgress}) =>
      _api.upload('${Api.documents}/$type', files: {'file': file}, onProgress: onProgress);

  /// Ek dosya ekleme: `POST /documents/additional` multipart `file`
  /// (tip kodu `additional` ile aynı uç).
  /// DOĞRULANMADI: eski uygulamada ek dosya ekleme arayüzü yoktu.
  Future<void> uploadAdditional(UploadFile file, {void Function(int, int)? onProgress}) =>
      _api.upload(Api.additionalDocuments, files: {'file': file}, onProgress: onProgress);

  /// Zorunlu evrakı silme.
  /// DOĞRULANMADI: eski uygulamada bu uç tanımlı değildi; `DELETE /documents/{tip}` varsayıldı.
  Future<void> delete(String type) => _api.delete('${Api.documents}/$type');

  /// `DELETE /documents/additional/{id}`.
  Future<void> deleteAdditional(int id) => _api.delete('${Api.additionalDocuments}/$id');
}
