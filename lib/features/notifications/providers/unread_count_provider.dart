import 'package:flutter_riverpod/flutter_riverpod.dart';

// YER TUTUCU: işçi tarafından yazılacak.
// Sözleşme: `ref.watch(unreadNotificationsCountProvider)` bir `int` döndürmeli
// (okunmamış bildirim sayısı). Sağlayıcı tipi değiştirilebilir.
final unreadNotificationsCountProvider = Provider<int>((ref) => 0);
