import 'package:amplify_flutter/amplify_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quickstock/core/auth/data/auth_repository.dart';
import 'package:quickstock/core/auth/domain/user_role.dart';
import 'package:quickstock/core/l10n/app_localizations.dart';
import 'package:quickstock/core/l10n/language_toggle_button.dart';
import 'package:quickstock/features/auth/presentation/screens/customer_register_screen.dart';
import 'package:quickstock/features/auth/presentation/screens/email_confirmation_screen.dart';
import 'package:quickstock/features/settings/presentation/providers/store_profile_provider.dart';

enum LoginPortalType { customer, staff }

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  LoginPortalType _selectedPortal = LoginPortalType.customer;
  bool _obscurePassword = true;
  bool _isLoading = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleSignIn() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final s = ref.read(appStringsProvider);
      final authRepo = ref.read(authRepositoryProvider);
      final email = _emailController.text.trim();
      final password = _passwordController.text;
      final isStaffOrOwnerPortal =
          _selectedPortal == LoginPortalType.staff ||
          authRepo.isStoreOwnerEmail(email) ||
          authRepo.isPendingStoreOwner;

      final result = await authRepo.signIn(email, password);

      if (!mounted) return;

      if (result.isSignedIn) {
        if (isStaffOrOwnerPortal) {
          await authRepo.setActiveRoleOverride(UserRole.admin);
        }
        await ref
            .read(storeProfileProvider.notifier)
            .syncFromCognito(fallbackEmail: email);
        await ref.read(authStateProvider.notifier).refresh();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              s.tr(
                es: '¡Sesión iniciada con éxito! Bienvenido a QuickStock.',
                en: 'Signed in successfully! Welcome to QuickStock.',
              ),
            ),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.of(context).popUntil((route) => route.isFirst);
      } else if (result.nextStep.signInStep ==
          AuthSignInStep.confirmSignInWithNewPassword) {
        setState(() => _isLoading = false);
        await _showNewPasswordDialog();
      } else if (result.nextStep.signInStep == AuthSignInStep.confirmSignUp) {
        setState(() => _isLoading = false);
        await _navigateToEmailConfirmation(email, password);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              s.tr(
                es: 'Siguiente paso: ${result.nextStep.signInStep.name}',
                en: 'Next step: ${result.nextStep.signInStep.name}',
              ),
            ),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      if (e.toString().contains('UserNotConfirmed')) {
        final email = _emailController.text.trim();
        final password = _passwordController.text;
        setState(() => _isLoading = false);
        await _navigateToEmailConfirmation(email, password);
        return;
      }
      final s = ref.read(appStringsProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            s.tr(
              es: 'Error al iniciar sesión: ${e.toString()}',
              en: 'Sign in failed: ${e.toString()}',
            ),
          ),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _navigateToEmailConfirmation(
    String email,
    String password,
  ) async {
    final s = ref.read(appStringsProvider);
    final authRepo = ref.read(authRepositoryProvider);

    if (Amplify.isConfigured) {
      try {
        await Amplify.Auth.resendSignUpCode(username: email);
      } catch (_) {
        // Non-fatal if code was recently sent
      }
    }

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          s.tr(
            es: 'Tu cuenta aún no está verificada. Te enviamos un código de 6 dígitos a $email.',
            en: 'Account not yet confirmed. A 6-digit verification code was sent to $email.',
          ),
        ),
        backgroundColor: Colors.blue,
      ),
    );

    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => EmailConfirmationScreen(
          email: email,
          password: password,
          isStoreOwner:
              authRepo.isPendingStoreOwner ||
              _selectedPortal == LoginPortalType.staff,
        ),
      ),
    );
  }

  Future<void> _showNewPasswordDialog() async {
    final newPasswordController = TextEditingController();
    final dialogFormKey = GlobalKey<FormState>();
    bool obscure = true;
    final s = ref.read(appStringsProvider);

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Row(
                children: [
                  const Icon(Icons.password, color: Colors.blue),
                  const SizedBox(width: 8),
                  Text(
                    s.tr(
                      es: 'Crear Nueva Contraseña',
                      en: 'Set New Password',
                    ),
                  ),
                ],
              ),
              content: Form(
                key: dialogFormKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.tr(
                        es: 'Se detectó una contraseña temporal. Por favor define tu nueva contraseña permanente para continuar.',
                        en: 'Temporary password detected. Please set your new permanent password to continue.',
                      ),
                      style: const TextStyle(fontSize: 14),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: newPasswordController,
                      obscureText: obscure,
                      decoration: InputDecoration(
                        labelText: s.tr(
                          es: 'Nueva Contraseña Permanente',
                          en: 'New Permanent Password',
                        ),
                        border: const OutlineInputBorder(),
                        suffixIcon: IconButton(
                          icon: Icon(
                            obscure ? Icons.visibility_off : Icons.visibility,
                          ),
                          onPressed: () {
                            setDialogState(() => obscure = !obscure);
                          },
                        ),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().length < 8) {
                          return s.tr(
                            es: 'La contraseña debe tener al menos 8 caracteres',
                            en: 'Password must be at least 8 characters long',
                          );
                        }
                        return null;
                      },
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: Text(s.tr(es: 'Cancelar', en: 'Cancel')),
                ),
                FilledButton(
                  onPressed: () async {
                    if (!dialogFormKey.currentState!.validate()) return;
                    try {
                      final authRepo = ref.read(authRepositoryProvider);
                      await authRepo.confirmSignInWithNewPasswordRequired(
                        newPasswordController.text,
                      );
                      await ref.read(authStateProvider.notifier).refresh();

                      if (!dialogContext.mounted) return;
                      Navigator.of(dialogContext).pop();

                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            s.tr(
                              es: '¡Contraseña actualizada con éxito! Bienvenido.',
                              en: 'Password updated successfully! Welcome.',
                            ),
                          ),
                          backgroundColor: Colors.green,
                        ),
                      );
                      Navigator.of(context).pop();
                    } catch (err) {
                      if (!dialogContext.mounted) return;
                      ScaffoldMessenger.of(dialogContext).showSnackBar(
                        SnackBar(
                          content: Text(
                            s.tr(
                              es: 'Error al actualizar contraseña: $err',
                              en: 'Failed to update password: $err',
                            ),
                          ),
                          backgroundColor: Theme.of(context).colorScheme.error,
                        ),
                      );
                    }
                  },
                  child: Text(
                    s.tr(
                      es: 'Confirmar Nueva Contraseña',
                      en: 'Confirm New Password',
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );

    newPasswordController.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = ref.watch(appStringsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(s.tr(es: 'Iniciar Sesión', en: 'Sign In')),
        centerTitle: true,
        actions: const [
          LanguageToggleButton(),
          SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding:
                const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primaryContainer,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.inventory_2,
                        size: 48,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'QuickStock',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    s.tr(
                      es: 'Plataforma Multi-Rol de Inventario y Entregas',
                      en: 'Multi-Role Inventory & Delivery Platform',
                    ),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Segmented portal switch
                  SegmentedButton<LoginPortalType>(
                    segments: [
                      ButtonSegment<LoginPortalType>(
                        value: LoginPortalType.customer,
                        label: Text(
                          s.tr(
                            es: 'Acceso Clientes',
                            en: 'Customer Sign In',
                          ),
                        ),
                        icon: const Icon(Icons.person_outline),
                      ),
                      ButtonSegment<LoginPortalType>(
                        value: LoginPortalType.staff,
                        label: Text(
                          s.tr(
                            es: 'Portal de Personal',
                            en: 'Staff Portal',
                          ),
                        ),
                        icon: const Icon(Icons.badge_outlined),
                      ),
                    ],
                    selected: {_selectedPortal},
                    onSelectionChanged: (newSelection) {
                      setState(() {
                        _selectedPortal = newSelection.first;
                      });
                    },
                  ),
                  const SizedBox(height: 20),

                  // Portal context notice
                  if (_selectedPortal == LoginPortalType.staff)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color:
                            theme.colorScheme.tertiaryContainer.withAlpha(128),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: theme.colorScheme.tertiary.withAlpha(77),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.info_outline,
                            size: 20,
                            color: theme.colorScheme.onTertiaryContainer,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              s.tr(
                                es: 'Portal de Personal (Gerentes, Conductores, Almacén). Los usuarios nuevos deben usar la contraseña temporal enviada por correo.',
                                en: 'Staff Portal (Managers, Drivers, Warehouse). First-time users should use the temporary password sent by email.',
                              ),
                              style: TextStyle(
                                fontSize: 12,
                                color: theme.colorScheme.onTertiaryContainer,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (_selectedPortal == LoginPortalType.staff)
                    const SizedBox(height: 16),

                  // Login Form
                  Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextFormField(
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          autocorrect: false,
                          decoration: InputDecoration(
                            labelText: s.tr(
                              es: 'Correo Electrónico',
                              en: 'Email Address',
                            ),
                            hintText: 'nombre@ejemplo.com',
                            prefixIcon: const Icon(Icons.email_outlined),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return s.tr(
                                es: 'Por favor ingresa tu correo electrónico',
                                en: 'Please enter your email',
                              );
                            }
                            final emailRegex =
                                RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,}$');
                            if (!emailRegex.hasMatch(value.trim())) {
                              return s.tr(
                                es: 'Por favor ingresa un correo electrónico válido',
                                en: 'Please enter a valid email address',
                              );
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _passwordController,
                          obscureText: _obscurePassword,
                          decoration: InputDecoration(
                            labelText: s.tr(es: 'Contraseña', en: 'Password'),
                            prefixIcon: const Icon(Icons.lock_outline),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            suffixIcon: IconButton(
                              icon: Icon(
                                _obscurePassword
                                    ? Icons.visibility_off
                                    : Icons.visibility,
                              ),
                              onPressed: () {
                                setState(() {
                                  _obscurePassword = !_obscurePassword;
                                });
                              },
                            ),
                          ),
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return s.tr(
                                es: 'Por favor ingresa tu contraseña',
                                en: 'Please enter your password',
                              );
                            }
                            if (value.length < 6) {
                              return s.tr(
                                es: 'La contraseña debe tener al menos 6 caracteres',
                                en: 'Password must be at least 6 characters',
                              );
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 24),

                        // Submit Button
                        FilledButton(
                          onPressed: _isLoading ? null : _handleSignIn,
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: _isLoading
                              ? const SizedBox(
                                  height: 20,
                                  width: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : Text(
                                  _selectedPortal == LoginPortalType.customer
                                      ? s.tr(
                                          es: 'Ingresar como Cliente',
                                          en: 'Sign In as Customer',
                                        )
                                      : s.tr(
                                          es: 'Ingresar al Portal de Personal',
                                          en: 'Sign In to Staff Portal',
                                        ),
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Customer account creation link
                  if (_selectedPortal == LoginPortalType.customer)
                    Center(
                      child: TextButton(
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (context) =>
                                  const CustomerRegisterScreen(),
                            ),
                          );
                        },
                        child: Text(
                          s.tr(
                            es: '¿No tienes cuenta? Crear Cuenta',
                            en: 'Don\'t have an account? Create Customer Account',
                          ),
                        ),
                      ),
                    ),

                  const SizedBox(height: 12),
                  const Divider(),
                  const SizedBox(height: 8),

                  // Continue as guest
                  Center(
                    child: TextButton.icon(
                      onPressed: () {
                        Navigator.of(context).pop();
                      },
                      icon: const Icon(Icons.storefront_outlined),
                      label: Text(
                        s.tr(
                          es: 'Continuar como Invitado',
                          en: 'Continue as Guest',
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
