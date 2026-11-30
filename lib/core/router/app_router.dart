import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/about/presentation/about_screen.dart';
import '../../features/advance/presentation/advance_screen.dart';
import '../../features/application/presentation/application_form_screen.dart';
import '../../features/attendance/presentation/qr_attendance_screen.dart';
import '../../features/auth/presentation/forgot_password_screen.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/register_screen.dart';
import '../../features/dashboard/presentation/dashboard_screen.dart';
import '../../features/documents/presentation/document_viewer_screen.dart';
import '../../features/documents/presentation/documents_screen.dart';
import '../../features/finance/presentation/finance_screen.dart';
import '../../features/job_listings/presentation/job_detail_screen.dart';
import '../../features/job_listings/presentation/job_listings_screen.dart';
import '../../features/job_listings/presentation/my_applications_screen.dart';
import '../../features/notifications/presentation/notification_settings_screen.dart';
import '../../features/notifications/presentation/notifications_screen.dart';
import '../../features/profile/presentation/contact_info_screen.dart';
import '../../features/profile/presentation/education_info_screen.dart';
import '../../features/profile/presentation/personal_info_screen.dart';
import '../../features/profile/presentation/profile_screen.dart';
import '../../features/profile/presentation/work_info_screen.dart';
import '../../features/settings/presentation/change_password_screen.dart';
import '../../features/settings/presentation/settings_screen.dart';
import '../../features/support/presentation/support_screen.dart';
import '../layout/app_shell.dart';
import '../layout/splash_screen.dart';
import '../providers.dart';
import '../session/session_models.dart';
import 'app_routes.dart';

final _rootKey = GlobalKey<NavigatorState>(debugLabel: 'root');

/// Oturum değişince yönlendirmeleri yeniden değerlendirmek için.
class _SessionListenable extends ChangeNotifier {
  void ping() => notifyListeners();
}

final routerProvider = Provider<GoRouter>((ref) {
  final listenable = _SessionListenable();
  ref.listen<SessionState>(sessionProvider, (prev, next) {
    if (prev?.status != next.status || prev?.isApproved != next.isApproved) listenable.ping();
  });
  ref.onDispose(listenable.dispose);

  String home(SessionState s) => s.isApproved ? AppRoutes.dashboard : AppRoutes.jobs;

  return GoRouter(
    navigatorKey: _rootKey,
    initialLocation: AppRoutes.splash,
    refreshListenable: listenable,
    redirect: (context, state) {
      final s = ref.read(sessionProvider);
      final path = state.matchedLocation;
      final from = state.uri.queryParameters['from'];

      if (s.isUnknown) return path == AppRoutes.splash ? null : '${AppRoutes.splash}?from=${Uri.encodeComponent(state.uri.toString())}';
      if (path == AppRoutes.splash || path == '/') {
        if (from != null && from.isNotEmpty && !from.startsWith(AppRoutes.splash)) return from;
        return home(s);
      }

      if (s.isAuthenticated && (path == AppRoutes.login || path == AppRoutes.register)) {
        return (from != null && from.isNotEmpty) ? from : home(s);
      }
      if (s.isGuest && !AppRoutes.isPublic(path)) {
        return '${AppRoutes.login}?from=${Uri.encodeComponent(state.uri.toString())}';
      }
      if (AppRoutes.needsApproval(path) && !s.isApproved) return AppRoutes.jobs;
      return null;
    },
    routes: [
      GoRoute(path: '/', redirect: (_, _) => AppRoutes.splash),
      GoRoute(path: AppRoutes.splash, builder: (_, _) => const SplashScreen()),
      GoRoute(
        path: AppRoutes.login,
        builder: (_, st) => LoginScreen(from: st.uri.queryParameters['from']),
      ),
      GoRoute(path: AppRoutes.register, builder: (_, _) => const RegisterScreen()),
      GoRoute(path: AppRoutes.forgotPassword, builder: (_, _) => const ForgotPasswordScreen()),
      GoRoute(path: AppRoutes.applicationForm, builder: (_, _) => const ApplicationFormScreen()),
      GoRoute(
        path: AppRoutes.documentViewer,
        builder: (_, st) => DocumentViewerScreen(
          url: st.uri.queryParameters['url'] ?? '',
          title: st.uri.queryParameters['title'],
        ),
      ),
      GoRoute(
        path: AppRoutes.qr,
        builder: (_, st) => QrAttendanceScreen(
          jobId: int.tryParse(st.uri.queryParameters['job'] ?? ''),
          mode: st.uri.queryParameters['mode'],
        ),
      ),
      ShellRoute(
        builder: (context, state, child) => AppShell(location: state.matchedLocation, child: child),
        routes: [
          GoRoute(path: AppRoutes.dashboard, builder: (_, _) => const DashboardScreen()),
          GoRoute(
            path: AppRoutes.jobs,
            builder: (_, _) => const JobListingsScreen(),
            routes: [
              GoRoute(
                path: ':id',
                builder: (_, st) => JobDetailScreen(jobId: int.tryParse(st.pathParameters['id'] ?? '') ?? 0),
              ),
            ],
          ),
          GoRoute(path: AppRoutes.myApplications, builder: (_, _) => const MyApplicationsScreen()),
          GoRoute(path: AppRoutes.notifications, builder: (_, _) => const NotificationsScreen()),
          GoRoute(
            path: AppRoutes.profile,
            builder: (_, _) => const ProfileScreen(),
            routes: [
              GoRoute(path: 'personal', builder: (_, _) => const PersonalInfoScreen()),
              GoRoute(path: 'contact', builder: (_, _) => const ContactInfoScreen()),
              GoRoute(path: 'education', builder: (_, _) => const EducationInfoScreen()),
              GoRoute(path: 'work-info', builder: (_, _) => const WorkInfoScreen()),
            ],
          ),
          GoRoute(path: AppRoutes.documents, builder: (_, _) => const DocumentsScreen()),
          GoRoute(path: AppRoutes.advance, builder: (_, _) => const AdvanceScreen()),
          GoRoute(path: AppRoutes.finance, builder: (_, _) => const FinanceScreen()),
          GoRoute(
            path: AppRoutes.settings,
            builder: (_, _) => const SettingsScreen(),
            routes: [
              GoRoute(path: 'password', builder: (_, _) => const ChangePasswordScreen()),
              GoRoute(path: 'notifications', builder: (_, _) => const NotificationSettingsScreen()),
            ],
          ),
          GoRoute(path: AppRoutes.support, builder: (_, _) => const SupportScreen()),
          GoRoute(path: AppRoutes.about, builder: (_, _) => const AboutScreen()),
        ],
      ),
    ],
    errorBuilder: (context, state) => Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.search_off_rounded, size: 48),
            const SizedBox(height: 12),
            const Text('Sayfa bulunamadı'),
            TextButton(onPressed: () => context.go('/'), child: const Text('Ana sayfaya dön')),
          ],
        ),
      ),
    ),
  );
});
