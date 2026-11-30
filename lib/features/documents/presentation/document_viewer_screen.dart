import 'package:flutter/material.dart';

import '../../../core/widgets/coming_soon.dart';

// YER TUTUCU: işçi tarafından yazılacak. Sınıf adı ve kurucu imzası değişmemeli.
class DocumentViewerScreen extends StatelessWidget {
  const DocumentViewerScreen({super.key, required this.url, this.title});

  final String url;
  final String? title;

  @override
  Widget build(BuildContext context) => const ComingSoonPage(title: 'Belge');
}