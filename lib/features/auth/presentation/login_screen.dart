import 'package:flutter/material.dart';

import '../../../core/widgets/coming_soon.dart';

// YER TUTUCU: işçi tarafından yazılacak. Sınıf adı ve kurucu imzası değişmemeli.
class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key, this.from});

  final String? from;

  @override
  Widget build(BuildContext context) => const ComingSoonPage(title: 'Giriş Yap');
}