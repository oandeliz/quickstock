import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quickstock/core/auth/data/auth_repository.dart';
import 'package:quickstock/core/auth/presentation/auth_gatekeeper.dart';
import 'package:quickstock/core/l10n/app_localizations.dart';

class StoreConfiguration {
  final String storeId;
  final String storeName;
  final String currencySymbol;

  const StoreConfiguration({
    required this.storeId,
    required this.storeName,
    this.currencySymbol = '\$',
  });
}

final activeStoreConfigProvider =
    FutureProvider<StoreConfiguration>((ref) async {
  return const StoreConfiguration(
    storeId: 'store_default',
    storeName: 'QuickStock Fulfillment Hub',
  );
});

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animationController;
  late final Animation<double> _scaleAnimation;
  late final Animation<double> _fadeAnimation;

  bool _hasCompletedInit = false;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    );

    _scaleAnimation = Tween<double>(begin: 0.78, end: 1.0).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: Curves.easeOutBack,
      ),
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: Curves.easeIn,
      ),
    );

    _animationController.forward();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      FlutterNativeSplash.remove();
    });
    _initializeAndTransition();
  }

  Future<void> _verifyLocalPersistence() async {
    try {
      // Verify store configuration and local persistence provider availability
      await ref.read(activeStoreConfigProvider.future);
    } catch (_) {
      // Non-fatal in test/mocked environments
    }
  }

  Future<void> _initializeAndTransition() async {
    final minimumDelay = Future<void>.delayed(
      const Duration(milliseconds: 1200),
    );

    try {
      await Future.wait([
        minimumDelay,
        ref.read(authStateProvider.future),
        _verifyLocalPersistence(),
      ]);
    } catch (_) {
      await minimumDelay;
    }

    if (!mounted) return;
    setState(() {
      _hasCompletedInit = true;
    });
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = ref.watch(appStringsProvider);

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 450),
      switchInCurve: Curves.easeInOut,
      switchOutCurve: Curves.easeInOut,
      transitionBuilder: (child, animation) {
        return FadeTransition(opacity: animation, child: child);
      },
      child: _hasCompletedInit
          ? const AuthGatekeeper(key: ValueKey('auth_gatekeeper'))
          : Scaffold(
              key: const ValueKey('splash_scaffold'),
              body: Container(
                width: double.infinity,
                height: double.infinity,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      theme.colorScheme.primary,
                      Colors.deepPurple.shade900,
                    ],
                  ),
                ),
                child: SafeArea(
                  child: Center(
                    child: FadeTransition(
                      opacity: _fadeAnimation,
                      child: ScaleTransition(
                        scale: _scaleAnimation,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(24),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.14),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.28),
                                  width: 2,
                                ),
                              ),
                              child: const Icon(
                                Icons.inventory_2_rounded,
                                size: 68,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 24),
                            Text(
                              'QuickStock',
                              style: theme.textTheme.headlineLarge?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.8,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              s.tr(
                                es: 'Inventario sin Conexión y Entregas al Instante',
                                en: 'Offline-First Inventory & Instant Delivery',
                              ),
                              style: theme.textTheme.bodyLarge?.copyWith(
                                color: Colors.white.withValues(alpha: 0.85),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 36),
                            const SizedBox(
                              width: 28,
                              height: 28,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}

