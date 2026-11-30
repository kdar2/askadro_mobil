import 'package:flutter/material.dart';

import '../../../core/widgets/coming_soon.dart';

// YER TUTUCU: işçi tarafından yazılacak. Sınıf adı ve kurucu imzası değişmemeli.
class QrAttendanceScreen extends StatelessWidget {
  const QrAttendanceScreen({super.key, this.jobId, this.mode});

  final int? jobId;
  /// "in" | "out" | null
  final String? mode;

  @override
  Widget build(BuildContext context) => const ComingSoonPage(title: 'Giriş / Çıkış');
}