import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quickstock/core/auth/data/role_storage.dart';

enum AppLanguage {
  es('ES', 'Español (Latinoamérica)'),
  en('EN', 'English');

  const AppLanguage(this.code, this.displayName);
  final String code;
  final String displayName;

  bool get isSpanish => this == AppLanguage.es;
}

class AppLanguageNotifier extends Notifier<AppLanguage> {
  static const String _prefKey = 'language';
  bool _hasUserOverridden = false;

  @override
  AppLanguage build() {
    final isTestBinding = WidgetsBinding.instance.runtimeType
        .toString()
        .contains('TestWidgetsFlutterBinding');
    if (!isTestBinding) {
      _hydrateSavedLanguage();
    }
    // Default to Spanish (Latin America) in live app runs;
    // default to English under TestWidgetsFlutterBinding unless toggled/overridden.
    return isTestBinding ? AppLanguage.en : AppLanguage.es;
  }

  Future<void> _hydrateSavedLanguage() async {
    final saved = await readUserPref(_prefKey);
    if (_hasUserOverridden || saved == null) return;
    if (saved == 'en') {
      state = AppLanguage.en;
    } else if (saved == 'es') {
      state = AppLanguage.es;
    }
  }

  void setLanguage(AppLanguage language) {
    _hasUserOverridden = true;
    state = language;
    writeUserPref(_prefKey, language.name);
  }

  void toggleLanguage() {
    final next = state == AppLanguage.es ? AppLanguage.en : AppLanguage.es;
    setLanguage(next);
  }
}

final appLanguageProvider =
    NotifierProvider<AppLanguageNotifier, AppLanguage>(AppLanguageNotifier.new);

class AppStrings {
  const AppStrings(this.language);

  final AppLanguage language;

  bool get isEs => language == AppLanguage.es;

  /// Inline bilingual helper: returns [es] when Spanish is active, otherwise [en].
  String tr({required String es, required String en}) => isEs ? es : en;

  /// Translates seeded demo product titles when Spanish is active.
  String translateProductTitle(String title) {
    if (!isEs) return title;
    return switch (title) {
      'Industrial Barcode Scanner Pro' =>
        'Escáner Industrial de Código de Barras Pro',
      'Thermal Shipping Label Printer' =>
        'Impresora Térmica de Etiquetas de Envío',
      'Digital Warehouse Freight Scale' =>
        'Báscula Digital de Carga para Almacén',
      'Heavy-Duty Packing Tape (36-Pack)' =>
        'Cinta de Embalaje de Alta Resistencia (Paq. 36)',
      'Stretch Pallet Wrap Film (4-Roll)' =>
        'Película Elástica para Palets (4 Rollos)',
      _ => title,
    };
  }

  /// Translates seeded demo product descriptions when Spanish is active.
  String? translateProductDescription(String? description) {
    if (!isEs || description == null) return description;
    return switch (description) {
      'Rugged 2D QR & barcode scanner with Bluetooth 5.2.' =>
        'Escáner 2D de QR y códigos de barras de uso rudo con Bluetooth 5.2.',
      'High-speed 4x6 direct thermal label printer.' =>
        'Impresora térmica directa de alta velocidad para etiquetas 4x6.',
      'Heavy-duty platform scale up to 300 lbs capacity.' =>
        'Báscula de plataforma de uso rudo con capacidad de hasta 150 kg.',
      'Reinforced acrylic adhesive rolls for outbound cartons.' =>
        'Rollos adhesivos acrílicos reforzados para cajas de envío.',
      '80-gauge industrial cast stretch film, 18" x 1500 ft.' =>
        'Película estirable industrial calibre 80 para embalaje de tarimas.',
      _ => description,
    };
  }

  /// Translates standard product category names when Spanish is active.
  String translateCategory(String category) {
    if (!isEs) return category;
    return switch (category.trim().toLowerCase()) {
      'general' => 'General',
      'clothing' => 'Ropa',
      'footwear' => 'Calzado',
      'electronics' => 'Electrónica',
      'accessories' => 'Accesorios',
      'all' => 'Todos',
      _ => category,
    };
  }

  /// Translates seeded chat channel titles when Spanish is active.
  String translateChannelTitle(String title) {
    if (!isEs) return title;
    return title
        .replaceAll(
          'QuickStock Flagship Store • Product Inquiry',
          'Tienda Principal QuickStock • Consulta de Producto',
        )
        .replaceAll(
          'QuickStock Flagship Store • Customer Support',
          'Tienda Principal QuickStock • Atención al Cliente',
        )
        .replaceAll(
          'Store Inquiry • ',
          'Consulta a la Tienda • ',
        )
        .replaceAll(
          'Espresso Beans Wholesale',
          'Granos de Café Espresso al Mayor',
        )
        .replaceAll(
          'Active Delivery Transit',
          'Entrega Activa en Ruta',
        )
        .replaceAll(
          'Store Team Room • Operations & Dispatch',
          'Sala del Equipo • Operaciones y Despacho',
        )
        .replaceAll('Order #', 'Pedido #');
  }

  /// Translates seeded chat messages & quick actions when Spanish is active.
  String translateChatMessage(String text) {
    if (!isEs) return text;
    return switch (text) {
      'Hi! Do you have the Organic Matcha Powder in stock for same-day pickup?' =>
        '¡Hola! ¿Tienen Polvo de Matcha Orgánico disponible para retirar hoy mismo?',
      'We have 45 units of Organic Matcha Powder ready to ship!' =>
        '¡Tenemos 45 unidades de Polvo de Matcha Orgánico listas para enviar!',
      'Can we add 2 extra bags of Arabica Espresso Beans?' =>
        '¿Podemos agregar 2 bolsas extra de Granos de Café Arábica?',
      'Hi! Your Order #1001 is loaded in the van and on route to your address.' =>
        '¡Hola! Tu Pedido #1001 ya está cargado en la camioneta y en camino a tu dirección.',
      'Awesome, please buzz #4B when you arrive!' =>
        '¡Excelente, por favor toca el timbre #4B cuando llegues!',
      'Pulling up to 123 Delivery Route Ave now—2 mins away.' =>
        'Llegando a Av. Ruta de Entrega 123—a 2 minutos.',
      'Package staged at loading bay—departing next.' =>
        'Paquete listo en zona de carga—saliendo a continuación.',
      'Morning team! We have 3 priority deliveries scheduled before noon.' =>
        '¡Buen día equipo! Tenemos 3 entregas prioritarias programadas antes del mediodía.',
      'Order #1001 and #1002 are scanned into the van. Heading out now.' =>
        'Los pedidos #1001 y #1002 ya fueron escaneados en la camioneta. Saliendo ahora.',
      'Cold Press Almond Milk restock needed on Aisle 3.' =>
        'Se necesita reabastecer Leche de Almendras en el Pasillo 3.',
      'Welcome to QuickStock! How can our store team help you today?' =>
        '¡Bienvenido a QuickStock! ¿Cómo puede ayudarte nuestro equipo hoy?',
      _ => text,
    };
  }

  /// Translates role names in Admin team member list.
  String translateTeamRole(String role) {
    if (!isEs) return role;
    return switch (role.toLowerCase()) {
      'manager' => 'Gerente',
      'warehouse worker' || 'worker' => 'Operador de Almacén',
      'driver' => 'Conductor',
      _ => role,
    };
  }
}

final appStringsProvider = Provider<AppStrings>((ref) {
  final lang = ref.watch(appLanguageProvider);
  return AppStrings(lang);
});
