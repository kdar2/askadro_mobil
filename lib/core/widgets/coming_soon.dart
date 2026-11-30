import 'package:flutter/material.dart';

import 'app_page.dart';
import 'states.dart';

/// Yer tutucu ekran. İşçiler kendi ekranlarını yazınca bu kullanımlar kalkar.
class ComingSoonPage extends StatelessWidget {
  const ComingSoonPage({super.key, required this.title});
  final String title;

  @override
  Widget build(BuildContext context) => AppPage(
        title: title,
        children: const [
          EmptyState(icon: Icons.construction_rounded, title: 'Hazırlanıyor', message: 'Bu ekran yapım aşamasında.'),
        ],
      );
}
