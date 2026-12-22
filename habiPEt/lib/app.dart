import 'package:flutter/material.dart';
import 'core/services/local_notification_service.dart';
import 'core/services/user_data_repository.dart';
import 'core/services/user_data_sync_controller.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_controller.dart';
import 'core/router/app_router.dart';
import 'core/widgets/app_scope.dart';
import 'features/auth/controller/auth_controller.dart';
import 'features/auth/repository/auth_repository.dart';
import 'features/pets/controller/pet_controller.dart';
import 'features/habits/controller/habit_controller.dart';
import 'features/badges/controller/badge_controller.dart';
import 'features/market/controller/market_controller.dart';
import 'features/cupboard/controller/cupboard_controller.dart';
import 'features/calendar/controller/calendar_controller.dart';
import 'features/notifications/controller/notification_controller.dart';
import 'features/profile/controller/profile_controller.dart';
import 'features/home/controller/home_controller.dart';

class HabiPetApp extends StatefulWidget {
  final AuthRepository? authRepository;
  final UserDataRepository? userDataRepository;
  final LocalNotificationService? notificationService;

  const HabiPetApp({
    super.key,
    this.authRepository,
    this.userDataRepository,
    this.notificationService,
  });

  @override
  State<HabiPetApp> createState() => _HabiPetAppState();
}

class _HabiPetAppState extends State<HabiPetApp> {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  late final ThemeController _themeController;
  late final AuthController _authController;
  late final UserDataSyncController _userDataSyncController;
  late final PetController _petController;
  late final HabitController _habitController;
  late final BadgeController _badgeController;
  late final MarketController _marketController;
  late final CupboardController _cupboardController;
  late final CalendarController _calendarController;
  late final NotificationController _notificationController;
  late final ProfileController _profileController;
  late final HomeController _homeController;
  bool _isSyncReady = false;

  @override
  void initState() {
    super.initState();
    _themeController = ThemeController();
    _petController = PetController();
    _habitController = HabitController();
    _badgeController = BadgeController();
    _marketController = MarketController();
    _cupboardController = CupboardController();
    _calendarController = CalendarController();
    _notificationController = NotificationController();
    _profileController = ProfileController();
    _homeController = HomeController();

    final UserDataRepository? effectiveDataRepo = widget.userDataRepository ??
        (widget.authRepository == null ? FirestoreUserDataRepository() : null);
    final LocalNotificationService effectiveNotifService =
        widget.notificationService ??
            (widget.authRepository == null
                ? FlutterLocalNotificationService()
                : const NoOpLocalNotificationService());

    _authController = AuthController(
      repository: widget.authRepository,
      onUserChanged: _handleUserChanged,
    );

    _userDataSyncController = UserDataSyncController(
      repository: effectiveDataRepo,
      notificationService: effectiveNotifService,
      authController: _authController,
      petController: _petController,
      habitController: _habitController,
      badgeController: _badgeController,
      marketController: _marketController,
      cupboardController: _cupboardController,
      calendarController: _calendarController,
      notificationController: _notificationController,
      profileController: _profileController,
      homeController: _homeController,
    );

    // Başlangıçta demo verisi göstermemek için temiz 1. gün durumuyla başla.
    _userDataSyncController.prepareFreshSession();
    _isSyncReady = true;
    final initialUid = _authController.currentUser?.id;
    if (initialUid != null) {
      _userDataSyncController.handleUserChanged(null, initialUid);
    }
  }

  void _handleUserChanged(String? previousUserId, String? nextUserId) {
    if (!_isSyncReady) return;
    _userDataSyncController.handleUserChanged(previousUserId, nextUserId);
    if (previousUserId != null && previousUserId != nextUserId) {
      _navigatorKey.currentState?.popUntil((route) => route.isFirst);
    }
  }

  @override
  void dispose() {
    _themeController.dispose();
    _userDataSyncController.dispose();
    _authController.dispose();
    _petController.dispose();
    _habitController.dispose();
    _badgeController.dispose();
    _marketController.dispose();
    _cupboardController.dispose();
    _calendarController.dispose();
    _notificationController.dispose();
    _profileController.dispose();
    _homeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      themeController: _themeController,
      authController: _authController,
      userDataSyncController: _userDataSyncController,
      petController: _petController,
      habitController: _habitController,
      badgeController: _badgeController,
      marketController: _marketController,
      cupboardController: _cupboardController,
      calendarController: _calendarController,
      notificationController: _notificationController,
      profileController: _profileController,
      homeController: _homeController,
      child: ListenableBuilder(
        listenable: _themeController,
        builder: (context, _) {
          return MaterialApp(
            navigatorKey: _navigatorKey,
            title: 'habiPEt',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: _themeController.themeMode,
            scrollBehavior: const _NoStretchScrollBehavior(),
            initialRoute: AppRouter.initialRoute,
            onGenerateRoute: AppRouter.onGenerateRoute,
          );
        },
      ),
    );
  }
}

/// Android/iOS esneme ve sıçrama efektini kapatıp düzgün kaydırma sağlar.
class _NoStretchScrollBehavior extends MaterialScrollBehavior {
  const _NoStretchScrollBehavior();

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    return child;
  }

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    return const ClampingScrollPhysics();
  }
}
