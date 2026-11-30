import 'package:flutter/material.dart';

import '../../../core/widgets/coming_soon.dart';

// YER TUTUCU: işçi tarafından yazılacak. Sınıf adı ve kurucu imzası değişmemeli.
class JobDetailScreen extends StatelessWidget {
  const JobDetailScreen({super.key, required this.jobId});

  final int jobId;

  @override
  Widget build(BuildContext context) => const ComingSoonPage(title: 'İlan Detayı');
}