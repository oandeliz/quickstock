import 'package:amplify_flutter/amplify_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quickstock/core/auth/data/auth_repository.dart';
import 'package:quickstock/core/l10n/app_localizations.dart';
import 'package:quickstock/core/l10n/language_toggle_button.dart';
import 'package:quickstock/features/settings/presentation/providers/store_profile_provider.dart';

class EmailConfirmationScreen extends ConsumerStatefulWidget {
  final String email;
  final String? password;
  final bool isStoreOwner;
  final String? storeName;
  final String? businessAddress;

  const EmailConfirmationScreen({
    super.key,
    required this.email,
    this.password,
    this.isStoreOwner = false,
    this.storeName,
    this.businessAddress,
  });

  @override
  ConsumerState<EmailConfirmationScreen> createState() =>
      _EmailConfirmationScreenState();
}

class _EmailConfirmationScreenState
    extends ConsumerState<EmailConfirmationScreen> {
  final _codeController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;
  bool _isResending = false;

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _handleConfirm() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final s = ref.read(appStringsProvider);
      final code = _codeController.text.trim();
      final authRepo = ref.read(authRepositoryProvider);
      final res = await authRepo.confirmSignUp(
        email: widget.email,
        confirmationCode: code,
        isStoreOwner: widget.isStoreOwner,
      );

      if (!mounted) return;

      if (res.isSignUpComplete) {
        ref.read(storeProfileProvider.notifier).updateProfile(
              ownerEmail: widget.email,
              storeName: widget.storeName,
              businessAddress: widget.businessAddress,
            );
        await ref.read(authStateProvider.notifier).completePostConfirmation(
              email: widget.email,
              password: widget.password,
              isStoreOwner: widget.isStoreOwner,
            );
        if ((widget.storeName != null && widget.storeName!.trim().isNotEmpty) ||
            (widget.businessAddress != null &&
                widget.businessAddress!.trim().isNotEmpty)) {
          await ref.read(storeProfileProvider.notifier).pushToCognito();
        }
        await ref
            .read(storeProfileProvider.notifier)
            .syncFromCognito(fallbackEmail: widget.email);

        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.isStoreOwner
                  ? s.tr(
                      es: '¡Tienda verificada! Bienvenido a tu Panel de Administración.',
                      en: 'Store verified! Welcome to your Admin Dashboard.',
                    )
                  : s.tr(
                      es: '¡Correo verificado con éxito! Bienvenido a QuickStock.',
                      en: 'Email verified successfully! Welcome to QuickStock.',
                    ),
            ),
            backgroundColor: Colors.green,
          ),
        );

        Navigator.of(context).popUntil((route) => route.isFirst);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              s.tr(
                es: 'Confirmación incompleta: ${res.nextStep.signUpStep.name}',
                en: 'Confirmation incomplete: ${res.nextStep.signUpStep.name}',
              ),
            ),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      final s = ref.read(appStringsProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            s.tr(
              es: 'Error de verificación: ${e.toString()}',
              en: 'Verification failed: ${e.toString()}',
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

  Future<void> _resendCode() async {
    setState(() => _isResending = true);
    try {
      final s = ref.read(appStringsProvider);
      if (Amplify.isConfigured) {
        await Amplify.Auth.resendSignUpCode(username: widget.email);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            s.tr(
              es: 'Código de confirmación reenviado a ${widget.email}',
              en: 'Confirmation code resent to ${widget.email}',
            ),
          ),
          backgroundColor: Colors.blue,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      final s = ref.read(appStringsProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            s.tr(
              es: 'Error al reenviar código: ${e.toString()}',
              en: 'Failed to resend code: ${e.toString()}',
            ),
          ),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isResending = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = ref.watch(appStringsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(s.tr(es: 'Verificar Correo', en: 'Verify Email')),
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
                const EdgeInsets.symmetric(horizontal: 24.0, vertical: 20.0),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primaryContainer,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.mark_email_read_outlined,
                      size: 48,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    s.tr(es: 'Confirma Tu Correo', en: 'Confirm Your Email'),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    s.tr(
                      es: 'Enviamos un código de confirmación de 6 dígitos a:\n${widget.email}',
                      en: 'We sent a 6-digit confirmation code to:\n${widget.email}',
                    ),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 28),
                  Form(
                    key: _formKey,
                    child: TextFormField(
                      controller: _codeController,
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      maxLength: 6,
                      style: const TextStyle(
                        fontSize: 24,
                        letterSpacing: 8,
                        fontWeight: FontWeight.bold,
                      ),
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                      ],
                      decoration: InputDecoration(
                        labelText: s.tr(
                          es: 'Código de Confirmación',
                          en: 'Confirmation Code',
                        ),
                        hintText: '123456',
                        counterText: '',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().length != 6) {
                          return s.tr(
                            es: 'Por favor ingresa el código de confirmación de 6 dígitos',
                            en: 'Please enter the 6-digit confirmation code',
                          );
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: _isLoading ? null : _handleConfirm,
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
                            s.tr(
                              es: 'Verificar y Completar',
                              en: 'Verify & Complete',
                            ),
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                  ),
                  const SizedBox(height: 16),
                  Center(
                    child: TextButton.icon(
                      onPressed: _isResending ? null : _resendCode,
                      icon: const Icon(Icons.refresh, size: 18),
                      label: Text(
                        _isResending
                            ? s.tr(
                                es: 'Reenviando código...',
                                en: 'Resending code...',
                              )
                            : s.tr(
                                es: '¿No recibiste el código? Reenviar',
                                en: 'Didn\'t receive code? Resend',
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
