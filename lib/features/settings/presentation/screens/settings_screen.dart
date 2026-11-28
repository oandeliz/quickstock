import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quickstock/core/auth/data/auth_repository.dart';
import 'package:quickstock/core/auth/domain/user_role.dart';
import 'package:quickstock/core/l10n/app_localizations.dart';
import 'package:quickstock/core/l10n/language_toggle_button.dart';
import 'package:quickstock/features/settings/presentation/providers/store_profile_provider.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _ownerNameCtrl;
  late final TextEditingController _ownerEmailCtrl;
  late final TextEditingController _ownerPhoneCtrl;
  late final TextEditingController _storeNameCtrl;
  late final TextEditingController _storeTaglineCtrl;
  late final TextEditingController _businessAddressCtrl;
  late String _selectedCurrency;
  bool _isSigningOut = false;

  static const List<String> _currencies = ['\$', 'MX\$', 'COL\$', 'S/', '€'];

  @override
  void initState() {
    super.initState();
    final profile = ref.read(storeProfileProvider);
    _ownerNameCtrl = TextEditingController(text: profile.ownerName);
    _ownerEmailCtrl = TextEditingController(text: profile.ownerEmail);
    _ownerPhoneCtrl = TextEditingController(text: profile.ownerPhone);
    _storeNameCtrl = TextEditingController(text: profile.storeName);
    _storeTaglineCtrl = TextEditingController(text: profile.storeTagline);
    _businessAddressCtrl = TextEditingController(text: profile.businessAddress);
    _selectedCurrency = _currencies.contains(profile.currencySymbol)
        ? profile.currencySymbol
        : '\$';
    _loadCurrentCognitoUserEmail();
  }

  Future<void> _loadCurrentCognitoUserEmail() async {
    try {
      await ref.read(storeProfileProvider.notifier).syncFromCognito();
      if (!mounted) return;
      final synced = ref.read(storeProfileProvider);
      setState(() {
        if (_ownerNameCtrl.text.trim().isEmpty && synced.ownerName.isNotEmpty) {
          _ownerNameCtrl.text = synced.ownerName;
        }
        if (_ownerEmailCtrl.text.trim().isEmpty &&
            synced.ownerEmail.isNotEmpty) {
          _ownerEmailCtrl.text = synced.ownerEmail;
        }
        if (_ownerPhoneCtrl.text.trim().isEmpty &&
            synced.ownerPhone.isNotEmpty) {
          _ownerPhoneCtrl.text = synced.ownerPhone;
        }
        if (_storeNameCtrl.text.trim().isEmpty && synced.storeName.isNotEmpty) {
          _storeNameCtrl.text = synced.storeName;
        }
        if (_businessAddressCtrl.text.trim().isEmpty &&
            synced.businessAddress.isNotEmpty) {
          _businessAddressCtrl.text = synced.businessAddress;
        }
      });
      final user = await ref.read(authRepositoryProvider).getCurrentUser();
      if (user != null && mounted && _ownerEmailCtrl.text.trim().isEmpty) {
        setState(() {
          _ownerEmailCtrl.text = user.username;
        });
      }
    } catch (_) {
      // Non-fatal in offline/guest mode
    }
  }

  @override
  void dispose() {
    _ownerNameCtrl.dispose();
    _ownerEmailCtrl.dispose();
    _ownerPhoneCtrl.dispose();
    _storeNameCtrl.dispose();
    _storeTaglineCtrl.dispose();
    _businessAddressCtrl.dispose();
    super.dispose();
  }

  void _saveSettings(AppStrings s) {
    if (!_formKey.currentState!.validate()) return;

    ref.read(storeProfileProvider.notifier).updateProfile(
          ownerName: _ownerNameCtrl.text.trim(),
          ownerEmail: _ownerEmailCtrl.text.trim(),
          ownerPhone: _ownerPhoneCtrl.text.trim(),
          storeName: _storeNameCtrl.text.trim(),
          storeTagline: _storeTaglineCtrl.text.trim(),
          businessAddress: _businessAddressCtrl.text.trim(),
          currencySymbol: _selectedCurrency,
        );
    ref.read(storeProfileProvider.notifier).pushToCognito();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          s.tr(
            es: '¡Información personal y de la tienda actualizada con éxito!',
            en: 'Personal and store information updated successfully!',
          ),
        ),
        backgroundColor: Colors.green,
      ),
    );
  }

  Future<void> _handleSignOut(AppStrings s) async {
    if (_isSigningOut) return;
    setState(() => _isSigningOut = true);

    try {
      await ref.read(authStateProvider.notifier).signOut();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            s.tr(
              es: 'Has cerrado sesión correctamente.',
              en: 'You have signed out successfully.',
            ),
          ),
        ),
      );
      Navigator.of(context).popUntil((route) => route.isFirst);
    } finally {
      if (mounted) {
        setState(() => _isSigningOut = false);
      }
    }
  }

  String _roleDisplayName(UserRole role, AppStrings s) {
    return switch (role) {
      UserRole.admin => s.tr(
          es: 'Dueño de Tienda / Admin',
          en: 'Store Owner / Admin',
        ),
      UserRole.manager => s.tr(es: 'Gerente de Tienda', en: 'Store Manager'),
      UserRole.worker => s.tr(
          es: 'Operador de Almacén (Worker)',
          en: 'Warehouse Worker',
        ),
      UserRole.driver => s.tr(
          es: 'Conductor de Entregas',
          en: 'Delivery Driver',
        ),
      UserRole.support => s.tr(es: 'Soporte', en: 'Support Staff'),
      UserRole.customer => s.tr(es: 'Cliente', en: 'Customer'),
      UserRole.guest => s.tr(es: 'Invitado', en: 'Guest'),
    };
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(appStringsProvider);
    final language = ref.watch(appLanguageProvider);
    final currentRole =
        ref.watch(authStateProvider).valueOrNull ?? UserRole.guest;
    final isStoreOwnerOrStaff = currentRole.isStaff;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          isStoreOwnerOrStaff
              ? s.tr(
                  es: 'Configuración y Perfil de Tienda',
                  en: 'Settings & Store Profile',
                )
              : s.tr(
                  es: 'Mi Cuenta y Configuración',
                  en: 'My Account & Settings',
                ),
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: const [
          LanguageToggleButton(),
          SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Current Role & Account Status Banner
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primaryContainer.withValues(
                          alpha: 0.5,
                        ),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: theme.colorScheme.primary.withValues(
                            alpha: 0.25,
                          ),
                        ),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 24,
                            backgroundColor: theme.colorScheme.primary,
                            child: Icon(
                              currentRole.canManageInventory
                                  ? Icons.storefront
                                  : Icons.person,
                              color: theme.colorScheme.onPrimary,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _ownerNameCtrl.text.trim().isEmpty
                                      ? s.tr(
                                          es: 'Mi Cuenta QuickStock',
                                          en: 'My QuickStock Account',
                                        )
                                      : _ownerNameCtrl.text.trim(),
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${s.tr(es: "Rol Activo", en: "Active Role")}: ${_roleDisplayName(currentRole, s)}',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: theme.colorScheme.primary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Section 1: Personal Information
                    Text(
                      s.tr(
                        es: 'Información Personal',
                        en: 'Personal Information',
                      ),
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _ownerNameCtrl,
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
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) {
                          return s.tr(
                            es: 'Por favor ingresa tu nombre',
                            en: 'Please enter your name',
                          );
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _ownerEmailCtrl,
                      keyboardType: TextInputType.emailAddress,
                      decoration: InputDecoration(
                        labelText: s.tr(
                          es: 'Correo Electrónico',
                          en: 'Email Address',
                        ),
                        prefixIcon: const Icon(Icons.email_outlined),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _ownerPhoneCtrl,
                      keyboardType: TextInputType.phone,
                      decoration: InputDecoration(
                        labelText: s.tr(
                          es: 'Teléfono / WhatsApp',
                          en: 'Phone / WhatsApp',
                        ),
                        prefixIcon: const Icon(Icons.phone_outlined),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),

                    if (isStoreOwnerOrStaff) ...[
                      // Section 2: Store Information (Only visible to Store Owners / Staff)
                      Text(
                        s.tr(
                          es: 'Información de la Tienda',
                          en: 'Store Information',
                        ),
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _storeNameCtrl,
                        decoration: InputDecoration(
                          labelText: s.tr(
                            es: 'Nombre de la Tienda',
                            en: 'Store Name',
                          ),
                          prefixIcon: const Icon(Icons.storefront_outlined),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        validator: (val) {
                          if (isStoreOwnerOrStaff &&
                              (val == null || val.trim().isEmpty)) {
                            return s.tr(
                              es: 'Por favor ingresa el nombre de la tienda',
                              en: 'Please enter the store name',
                            );
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _storeTaglineCtrl,
                        decoration: InputDecoration(
                          labelText: s.tr(
                            es: 'Eslogan / Descripción de la Tienda',
                            en: 'Store Tagline / Description',
                          ),
                          prefixIcon: const Icon(Icons.verified_outlined),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: TextFormField(
                              controller: _businessAddressCtrl,
                              decoration: InputDecoration(
                                labelText: s.tr(
                                  es: 'Dirección Comercial / Ciudad',
                                  en: 'Business Address / City',
                                ),
                                prefixIcon: const Icon(
                                  Icons.location_on_outlined,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: _selectedCurrency,
                              decoration: InputDecoration(
                                labelText: s.tr(es: 'Moneda', en: 'Currency'),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              items: _currencies
                                  .map(
                                    (c) => DropdownMenuItem(
                                      value: c,
                                      child: Text(c),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (val) {
                                if (val != null) {
                                  setState(() => _selectedCurrency = val);
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                    ],
                    FilledButton.icon(
                      onPressed: () => _saveSettings(s),
                      icon: const Icon(Icons.save_outlined),
                      label: Text(
                        s.tr(
                          es: 'Guardar Cambios',
                          en: 'Save Changes',
                        ),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Section 3: Switch Active View / Role & Language
                    Text(
                      s.tr(
                        es: 'Idioma y Cambio de Vista',
                        en: 'Language & Switch Active View',
                      ),
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Card(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        children: [
                          ListTile(
                            leading: const Icon(Icons.language),
                            title: Text(
                              s.tr(es: 'Idioma de la App', en: 'App Language'),
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(language.displayName),
                            trailing: FilledButton.tonal(
                              onPressed: () {
                                ref
                                    .read(appLanguageProvider.notifier)
                                    .toggleLanguage();
                              },
                              child: Text(
                                language.isSpanish
                                    ? 'Cambiar a EN'
                                    : 'Switch to ES',
                              ),
                            ),
                          ),
                          if (isStoreOwnerOrStaff) ...[
                            const Divider(height: 1),
                            ListTile(
                              leading: const Icon(Icons.swap_horiz_rounded),
                              title: Text(
                                s.tr(
                                  es: 'Cambiar Modo / Vista de Tienda',
                                  en: 'Switch Store / Role View',
                                ),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              subtitle: Text(
                                s.tr(
                                  es: 'Alternar entre Dueño de Tienda, Cliente, Almacén o Conductor',
                                  en: 'Switch between Store Owner, Customer, Warehouse, or Driver',
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(
                                16,
                                0,
                                16,
                                16,
                              ),
                              child: Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  for (final (role, labelEs, labelEn) in [
                                    (
                                      UserRole.admin,
                                      'Dueño de Tienda',
                                      'Store Owner',
                                    ),
                                    (
                                      UserRole.customer,
                                      'Tienda (Cliente)',
                                      'Storefront',
                                    ),
                                    (
                                      UserRole.worker,
                                      'Piso de Almacén',
                                      'Worker Floor',
                                    ),
                                    (UserRole.driver, 'Conductor', 'Driver'),
                                  ])
                                    ChoiceChip(
                                      label: Text(
                                        s.tr(es: labelEs, en: labelEn),
                                      ),
                                      selected: currentRole == role,
                                      onSelected: (_) async {
                                        await ref
                                            .read(authRepositoryProvider)
                                            .setActiveRoleOverride(role);
                                        await ref
                                            .read(authStateProvider.notifier)
                                            .refresh();
                                        if (context.mounted) {
                                          Navigator.of(context)
                                              .popUntil((r) => r.isFirst);
                                        }
                                      },
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 28),

                    // Section 4: Sign Out Button
                    OutlinedButton.icon(
                      onPressed:
                          _isSigningOut ? null : () => _handleSignOut(s),
                      icon: Icon(
                        Icons.logout_rounded,
                        color: theme.colorScheme.error,
                      ),
                      label: Text(
                        s.tr(es: 'Cerrar Sesión', en: 'Sign Out'),
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: theme.colorScheme.error,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        side: BorderSide(
                          color: theme.colorScheme.error,
                          width: 1.5,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
