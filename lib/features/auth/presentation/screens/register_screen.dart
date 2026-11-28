import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quickstock/core/auth/data/auth_repository.dart';
import 'package:quickstock/core/l10n/app_localizations.dart';
import 'package:quickstock/core/l10n/language_toggle_button.dart';
import 'package:quickstock/features/auth/presentation/screens/email_confirmation_screen.dart';
import 'package:quickstock/features/settings/presentation/providers/store_profile_provider.dart';

enum RegisterAccountType { shopper, storeOwner }

typedef CustomerRegisterScreen = RegisterScreen;

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _storeNameController = TextEditingController();
  final _businessAddressController = TextEditingController();

  RegisterAccountType _selectedAccountType = RegisterAccountType.shopper;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _isLoading = false;

  bool get _isStoreOwner =>
      _selectedAccountType == RegisterAccountType.storeOwner;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _storeNameController.dispose();
    _businessAddressController.dispose();
    super.dispose();
  }

  Future<void> _handleRegister() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final s = ref.read(appStringsProvider);
      final name = _nameController.text.trim();
      final email = _emailController.text.trim();
      final password = _passwordController.text;
      final storeName =
          _isStoreOwner ? _storeNameController.text.trim() : null;
      final businessAddress =
          _isStoreOwner ? _businessAddressController.text.trim() : null;

      ref.read(storeProfileProvider.notifier).updateProfile(
            ownerName: name,
            ownerEmail: email,
            storeName:
                (storeName != null && storeName.isNotEmpty) ? storeName : null,
            businessAddress: businessAddress,
          );

      final authRepo = ref.read(authRepositoryProvider);
      final res = await authRepo.signUp(
        name: name,
        email: email,
        password: password,
        isStoreOwner: _isStoreOwner,
        storeName: storeName,
        businessAddress: businessAddress,
      );

      if (!mounted) return;

      if (!res.isSignUpComplete) {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (context) => EmailConfirmationScreen(
              email: email,
              password: password,
              isStoreOwner: _isStoreOwner,
              storeName: storeName,
              businessAddress: businessAddress,
            ),
          ),
        );
      } else {
        await ref.read(authStateProvider.notifier).completePostConfirmation(
              email: email,
              password: password,
              isStoreOwner: _isStoreOwner,
            );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _isStoreOwner
                  ? s.tr(
                      es: '¡Cuenta de Dueño de Tienda creada! Abriendo Panel de Administración.',
                      en: 'Store Owner account created! Launching Admin Dashboard.',
                    )
                  : s.tr(
                      es: '¡Cuenta creada con éxito! Por favor inicia sesión.',
                      en: 'Account created successfully! Please sign in.',
                    ),
            ),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    } catch (e) {
      if (!mounted) return;
      final s = ref.read(appStringsProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            s.tr(
              es: 'Error en el registro: ${e.toString()}',
              en: 'Registration failed: ${e.toString()}',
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = ref.watch(appStringsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _isStoreOwner
              ? s.tr(
                  es: 'Registrar Dueño de Tienda',
                  en: 'Register Store Owner',
                )
              : s.tr(
                  es: 'Crear Cuenta de Cliente',
                  en: 'Create Customer Account',
                ),
        ),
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
                        _isStoreOwner
                            ? Icons.storefront_outlined
                            : Icons.person_add_outlined,
                        size: 44,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    _isStoreOwner
                        ? s.tr(
                            es: 'Lanza Tu Tienda en QuickStock',
                            en: 'Launch Your Store on QuickStock',
                          )
                        : s.tr(
                            es: 'Únete a QuickStock',
                            en: 'Join QuickStock',
                          ),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _isStoreOwner
                        ? s.tr(
                            es: 'Configura el perfil de tu tienda para gestionar inventario, despachar conductores e invitar a tu equipo.',
                            en: 'Set up your store profile to manage inventory, dispatch drivers, and invite your team.',
                          )
                        : s.tr(
                            es: 'Crea una cuenta para rastrear entregas, guardar direcciones y pagar al instante.',
                            en: 'Create an account to track deliveries, save addresses, and access seamless checkout.',
                          ),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Account Type Segmented Selector
                  SegmentedButton<RegisterAccountType>(
                    segments: [
                      ButtonSegment<RegisterAccountType>(
                        value: RegisterAccountType.shopper,
                        label: Text(
                          s.tr(
                            es: 'Comprador / Cliente',
                            en: 'Shopper / Customer',
                          ),
                        ),
                        icon: const Icon(Icons.shopping_bag_outlined),
                      ),
                      ButtonSegment<RegisterAccountType>(
                        value: RegisterAccountType.storeOwner,
                        label: Text(
                          s.tr(es: 'Dueño de Tienda', en: 'Store Owner'),
                        ),
                        icon: const Icon(Icons.store_mall_directory_outlined),
                      ),
                    ],
                    selected: {_selectedAccountType},
                    onSelectionChanged: (selection) {
                      setState(() {
                        _selectedAccountType = selection.first;
                      });
                    },
                  ),
                  const SizedBox(height: 24),

                  Form(
                    key: _formKey,
                    child: Column(
                      children: [
                        TextFormField(
                          controller: _nameController,
                          textCapitalization: TextCapitalization.words,
                          decoration: InputDecoration(
                            labelText: s.tr(
                              es: 'Nombre Completo',
                              en: 'Full Name',
                            ),
                            prefixIcon: const Icon(Icons.person_outline),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return s.tr(
                                es: 'Por favor ingresa tu nombre completo',
                                en: 'Please enter your full name',
                              );
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),
                        if (_isStoreOwner) ...[
                          TextFormField(
                            controller: _storeNameController,
                            textCapitalization: TextCapitalization.words,
                            decoration: InputDecoration(
                              labelText: s.tr(
                                es: 'Nombre de la Tienda',
                                en: 'Store Name',
                              ),
                              hintText: 'Ferretería y Suministros Apex',
                              prefixIcon: const Icon(Icons.storefront_outlined),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            validator: (value) {
                              if (_isStoreOwner &&
                                  (value == null || value.trim().isEmpty)) {
                                return s.tr(
                                  es: 'Por favor ingresa el nombre de tu tienda',
                                  en: 'Please enter your store name',
                                );
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _businessAddressController,
                            textCapitalization: TextCapitalization.words,
                            decoration: InputDecoration(
                              labelText: s.tr(
                                es: 'Dirección Comercial / Ubicación',
                                en: 'Business Address / Location',
                              ),
                              hintText: 'Av. Comercio 500, Local 200',
                              prefixIcon:
                                  const Icon(Icons.location_on_outlined),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            validator: (value) {
                              if (_isStoreOwner &&
                                  (value == null || value.trim().isEmpty)) {
                                return s.tr(
                                  es: 'Por favor ingresa la dirección de tu negocio',
                                  en: 'Please enter your business address',
                                );
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 16),
                        ],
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
                                es: 'Por favor ingresa una contraseña',
                                en: 'Please enter a password',
                              );
                            }
                            if (value.length < 8) {
                              return s.tr(
                                es: 'La contraseña debe tener al menos 8 caracteres',
                                en: 'Password must be at least 8 characters long',
                              );
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _confirmPasswordController,
                          obscureText: _obscureConfirmPassword,
                          decoration: InputDecoration(
                            labelText: s.tr(
                              es: 'Confirmar Contraseña',
                              en: 'Confirm Password',
                            ),
                            prefixIcon: const Icon(Icons.lock_clock_outlined),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            suffixIcon: IconButton(
                              icon: Icon(
                                _obscureConfirmPassword
                                    ? Icons.visibility_off
                                    : Icons.visibility,
                              ),
                              onPressed: () {
                                setState(() {
                                  _obscureConfirmPassword =
                                      !_obscureConfirmPassword;
                                });
                              },
                            ),
                          ),
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return s.tr(
                                es: 'Por favor confirma tu contraseña',
                                en: 'Please confirm your password',
                              );
                            }
                            if (value != _passwordController.text) {
                              return s.tr(
                                es: 'Las contraseñas no coinciden',
                                en: 'Passwords do not match',
                              );
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 24),
                        FilledButton(
                          onPressed: _isLoading ? null : _handleRegister,
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            minimumSize: const Size.fromHeight(48),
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
                                  _isStoreOwner
                                      ? s.tr(
                                          es: 'Crear Cuenta de Dueño de Tienda',
                                          en: 'Create Store Owner Account',
                                        )
                                      : s.tr(
                                          es: 'Crear Cuenta',
                                          en: 'Create Account',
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
                  Center(
                    child: TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text(
                        s.tr(
                          es: '¿Ya tienes una cuenta? Inicia Sesión',
                          en: 'Already have an account? Sign In',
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
