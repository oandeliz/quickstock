import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:quickstock/core/auth/domain/user_role.dart';
import 'package:quickstock/core/database/app_database.dart';
import 'package:quickstock/core/l10n/app_localizations.dart';
import 'package:quickstock/core/l10n/language_toggle_button.dart';
import 'package:quickstock/features/admin/data/team_invitation_service.dart';
import 'package:quickstock/features/chat/data/chat_repository.dart';
import 'package:quickstock/features/chat/presentation/screens/chat_inbox_screen.dart';
import 'package:quickstock/features/customer/presentation/screens/customer_storefront_screen.dart';
import 'package:quickstock/features/delivery/presentation/screens/driver_dashboard_screen.dart';
import 'package:quickstock/features/inventory/domain/customization_zone_spec.dart';
import 'package:quickstock/features/inventory/presentation/providers/inventory_notifier.dart';
import 'package:quickstock/features/inventory/presentation/widgets/product_media_thumbnail.dart';
import 'package:quickstock/features/orders/presentation/providers/order_notifier.dart';
import 'package:quickstock/features/settings/presentation/providers/store_profile_provider.dart';
import 'package:quickstock/features/settings/presentation/screens/settings_screen.dart';
import 'package:quickstock/features/warehouse/presentation/screens/worker_floor_screen.dart';

class _VariantRowControllers {
  final String? id;
  final TextEditingController optionCtrl;
  final TextEditingController stockCtrl;
  final TextEditingController skuCtrl;

  _VariantRowControllers({
    this.id,
    String optionValue = '',
    String stock = '',
    String sku = '',
  })  : optionCtrl = TextEditingController(text: optionValue),
        stockCtrl = TextEditingController(text: stock),
        skuCtrl = TextEditingController(text: sku);

  void dispose() {
    optionCtrl.dispose();
    stockCtrl.dispose();
    skuCtrl.dispose();
  }
}

class _CustomizationZoneRowControllers {
  final String id;
  final TextEditingController zoneNameCtrl;
  final TextEditingController helperTextCtrl;
  final TextEditingController previewUrlCtrl;
  final TextEditingController maxTextLengthCtrl;
  final TextEditingController extraPriceCtrl;
  bool allowText;
  bool allowImage;
  bool allowColor;
  bool isRequired;
  String? pickedPhotoUri;

  _CustomizationZoneRowControllers({
    String? id,
    String zoneName = '',
    String helperText = '',
    String previewImageUrl = '',
    int? maxTextLength,
    double extraPrice = 0.0,
    this.allowText = true,
    this.allowImage = false,
    this.allowColor = false,
    this.isRequired = false,
  })  : id = id ?? '',
        zoneNameCtrl = TextEditingController(text: zoneName),
        helperTextCtrl = TextEditingController(text: helperText),
        previewUrlCtrl = TextEditingController(
          text: previewImageUrl.startsWith('data:') ? '' : previewImageUrl,
        ),
        pickedPhotoUri =
            previewImageUrl.startsWith('data:') ? previewImageUrl : null,
        maxTextLengthCtrl = TextEditingController(
          text: maxTextLength != null ? maxTextLength.toString() : '',
        ),
        extraPriceCtrl = TextEditingController(
          text: extraPrice.toStringAsFixed(2),
        );

  String? get effectivePreviewImageUrl {
    if (pickedPhotoUri != null && pickedPhotoUri!.trim().isNotEmpty) {
      return pickedPhotoUri!.trim();
    }
    final typed = previewUrlCtrl.text.trim();
    return typed.isEmpty ? null : typed;
  }

  void dispose() {
    zoneNameCtrl.dispose();
    helperTextCtrl.dispose();
    previewUrlCtrl.dispose();
    maxTextLengthCtrl.dispose();
    extraPriceCtrl.dispose();
  }
}

class AdminDashboardScreen extends ConsumerStatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  ConsumerState<AdminDashboardScreen> createState() =>
      _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends ConsumerState<AdminDashboardScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(storeProfileProvider.notifier).syncFromCognito();
    });
  }

  Future<void> _showAddProductModal(
    BuildContext context,
    AppStrings s, {
    ProductWithVariants? existing,
  }) async {
    final existingProduct = existing?.product;
    final mediaMap =
        ref.read(productMediaMapProvider).valueOrNull ?? const {};
    final existingMedia =
        existingProduct != null ? mediaMap[existingProduct.id] : null;
    final existingZones = existingProduct != null
        ? await ref
            .read(inventoryRepositoryProvider)
            .getCustomizationZones(existingProduct.id)
        : const <CustomizationZoneSpec>[];
    if (!context.mounted) return;

    final titleCtrl = TextEditingController(
      text: existingProduct?.title ?? '',
    );
    final skuCtrl = TextEditingController(
      text: (existing != null &&
              existing.isSingleItem &&
              existing.variants.isNotEmpty)
          ? existing.variants.first.sku
          : '',
    );
    final priceCtrl = TextEditingController(
      text: existingProduct != null
          ? existingProduct.price.toStringAsFixed(2)
          : '',
    );
    final stockCtrl = TextEditingController(
      text: existing != null && existing.isSingleItem
          ? existing.totalStock.toString()
          : '',
    );
    final descCtrl = TextEditingController(
      text: existingProduct?.description ?? '',
    );
    final variantLabelCtrl = TextEditingController(
      text: existingProduct?.variantLabel ?? 'Size',
    );
    final mediaUrlCtrl = TextEditingController(
      text: (existingMedia != null &&
              !existingMedia.mediaUrl.startsWith('data:'))
          ? existingMedia.mediaUrl
          : '',
    );

    const baseCategories = <String>[
      'General',
      'Clothing',
      'Footwear',
      'Electronics',
      'Accessories',
    ];
    final initialCategory = existingProduct?.category ?? 'General';
    final categories = baseCategories.contains(initialCategory)
        ? baseCategories
        : [initialCategory, ...baseCategories];
    String selectedCategory = initialCategory;
    bool isSingleItem = existing?.isSingleItem ?? true;
    bool isCustomizable =
        (existingProduct?.isCustomizable ?? false) || existingZones.isNotEmpty;

    final List<_CustomizationZoneRowControllers> zoneRows = existingZones
        .map(
          (z) => _CustomizationZoneRowControllers(
            id: z.id,
            zoneName: z.zoneName,
            helperText: z.helperText ?? '',
            previewImageUrl: z.previewImageUrl ?? '',
            maxTextLength: z.maxTextLength,
            extraPrice: z.extraPrice,
            allowText: z.allowText,
            allowImage: z.allowImage,
            allowColor: z.allowColor,
            isRequired: z.isRequired,
          ),
        )
        .toList();

    final List<_VariantRowControllers> variantRows =
        (existing != null && !existing.isSingleItem)
            ? existing.variants
                .map(
                  (v) => _VariantRowControllers(
                    id: v.id,
                    optionValue: v.optionValue,
                    stock: v.stockCount.toString(),
                    sku: v.sku,
                  ),
                )
                .toList()
            : [];

    String? pickedMediaDataUri = (existingMedia != null &&
            existingMedia.mediaUrl.startsWith('data:'))
        ? existingMedia.mediaUrl
        : null;
    String selectedMediaType = existingMedia?.mediaType ?? 'image';
    String? pickedFileName;
    final picker = ImagePicker();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            Future<void> pickPhoto(ImageSource source) async {
              try {
                final XFile? file = await picker.pickImage(
                  source: source,
                  maxWidth: 900,
                  maxHeight: 900,
                  imageQuality: 78,
                );
                if (file == null) return;
                final bytes = await file.readAsBytes();
                final base64Str = base64Encode(bytes);
                setModalState(() {
                  pickedMediaDataUri = 'data:image/jpeg;base64,$base64Str';
                  selectedMediaType = 'image';
                  pickedFileName = file.name;
                  mediaUrlCtrl.clear();
                });
              } catch (e) {
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      s.tr(
                        es: 'No se pudo abrir la galería/cámara: $e',
                        en: 'Could not open gallery/camera: $e',
                      ),
                    ),
                  ),
                );
              }
            }

            Future<void> pickVideo() async {
              try {
                final XFile? file = await picker.pickVideo(
                  source: ImageSource.gallery,
                  maxDuration: const Duration(seconds: 30),
                );
                if (file == null) return;
                setModalState(() {
                  pickedMediaDataUri =
                      file.path.isNotEmpty ? file.path : 'data:video/mp4;name=${file.name}';
                  selectedMediaType = 'video';
                  pickedFileName = file.name;
                  mediaUrlCtrl.clear();
                });
              } catch (e) {
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      s.tr(
                        es: 'No se pudo seleccionar el video: $e',
                        en: 'Could not select video: $e',
                      ),
                    ),
                  ),
                );
              }
            }

            final effectiveMediaUrl = pickedMediaDataUri ??
                (mediaUrlCtrl.text.trim().isNotEmpty
                    ? mediaUrlCtrl.text.trim()
                    : null);

            return SingleChildScrollView(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom,
                left: 20,
                right: 20,
                top: 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    existing == null
                        ? s.tr(
                            es: 'Agregar Nuevo Producto',
                            en: 'Add New Product',
                          )
                        : s.tr(
                            es: 'Editar Producto',
                            en: 'Edit Product',
                          ),
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Photo & Video Picker Section
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.deepPurple.withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: Colors.deepPurple.withValues(alpha: 0.2),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            if (effectiveMediaUrl != null) ...[
                              ProductMediaThumbnail(
                                mediaUrl: effectiveMediaUrl,
                                mediaType: selectedMediaType,
                                width: 64,
                                height: 64,
                                borderRadius: 10,
                                iconSize: 28,
                              ),
                              const SizedBox(width: 12),
                            ],
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    s.tr(
                                      es: 'Foto o Video del Producto',
                                      en: 'Product Photo or Video',
                                    ),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    pickedFileName != null
                                        ? '${selectedMediaType == "video" ? "🎥" : "📷"} $pickedFileName'
                                        : s.tr(
                                            es: 'Sube una foto/video desde tu galería o pega un enlace',
                                            en: 'Upload a photo/video from gallery or paste a link',
                                          ),
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: Colors.grey.shade700,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                            if (effectiveMediaUrl != null)
                              IconButton(
                                icon: const Icon(Icons.close, size: 18),
                                tooltip: s.tr(
                                  es: 'Quitar archivo',
                                  en: 'Remove media',
                                ),
                                onPressed: () {
                                  setModalState(() {
                                    pickedMediaDataUri = null;
                                    pickedFileName = null;
                                    selectedMediaType = 'image';
                                    mediaUrlCtrl.clear();
                                  });
                                },
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            OutlinedButton.icon(
                              onPressed: () => pickPhoto(ImageSource.gallery),
                              icon: const Icon(
                                Icons.photo_library_outlined,
                                size: 16,
                              ),
                              label: Text(
                                s.tr(es: 'Subir Foto', en: 'Pick Photo'),
                              ),
                            ),
                            OutlinedButton.icon(
                              onPressed: () => pickPhoto(ImageSource.camera),
                              icon: const Icon(
                                Icons.camera_alt_outlined,
                                size: 16,
                              ),
                              label: Text(
                                s.tr(es: 'Cámara', en: 'Camera'),
                              ),
                            ),
                            OutlinedButton.icon(
                              onPressed: pickVideo,
                              icon: const Icon(
                                Icons.videocam_outlined,
                                size: 16,
                              ),
                              label: Text(
                                s.tr(es: 'Subir Video', en: 'Pick Video'),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: mediaUrlCtrl,
                          onChanged: (val) {
                            setModalState(() {
                              if (val.trim().isNotEmpty) {
                                pickedMediaDataUri = null;
                                pickedFileName = null;
                                final lower = val.trim().toLowerCase();
                                selectedMediaType = (lower.endsWith('.mp4') ||
                                        lower.endsWith('.mov') ||
                                        lower.endsWith('.webm'))
                                    ? 'video'
                                    : 'image';
                              }
                            });
                          },
                          decoration: InputDecoration(
                            labelText: s.tr(
                              es: 'O pegar URL de Imagen / Video (https://...)',
                              en: 'Or paste Image / Video URL (https://...)',
                            ),
                            prefixIcon: const Icon(Icons.link, size: 18),
                            isDense: true,
                            border: const OutlineInputBorder(),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: titleCtrl,
                    decoration: InputDecoration(
                      labelText: s.tr(
                        es: 'Nombre del Producto',
                        en: 'Product Title',
                      ),
                      border: const OutlineInputBorder(),
                    ),
                    textCapitalization: TextCapitalization.words,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: selectedCategory,
                    decoration: InputDecoration(
                      labelText: s.tr(es: 'Categoría', en: 'Category'),
                      border: const OutlineInputBorder(),
                    ),
                    items: categories
                        .map(
                          (cat) => DropdownMenuItem(
                            value: cat,
                            child: Text(s.translateCategory(cat)),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value == null) return;
                      setModalState(() {
                        selectedCategory = value;
                        if (variantLabelCtrl.text.trim().isEmpty ||
                            const ['Size', 'Storage', 'Model', 'Variant']
                                .contains(variantLabelCtrl.text.trim())) {
                          variantLabelCtrl.text = switch (value) {
                            'Electronics' => 'Storage',
                            'Accessories' => 'Model',
                            _ => 'Size',
                          };
                        }
                      });
                    },
                  ),
                  const SizedBox(height: 12),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      s.tr(
                        es: 'Artículo Único (Sin Variantes)',
                        en: 'Single Item (No Variants)',
                      ),
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                    subtitle: Text(
                      isSingleItem
                          ? s.tr(
                              es: 'Crea automáticamente una variante estándar.',
                              en: 'Auto-creates one Standard variant.',
                            )
                          : s.tr(
                              es: 'Agrega opciones como S, M, L, XL o 128GB, 256GB.',
                              en: 'Add multiple options like S, M, L, XL or 128GB, 256GB.',
                            ),
                      style: const TextStyle(fontSize: 12),
                    ),
                    value: isSingleItem,
                    onChanged: (val) {
                      setModalState(() {
                        isSingleItem = val;
                        if (!val && variantRows.isEmpty) {
                          variantRows.add(_VariantRowControllers());
                        }
                      });
                    },
                  ),
                  const SizedBox(height: 8),
                  if (isSingleItem) ...[
                    TextField(
                      controller: skuCtrl,
                      decoration: InputDecoration(
                        labelText: s.tr(
                          es: 'SKU (Opcional)',
                          en: 'SKU (Optional)',
                        ),
                        border: const OutlineInputBorder(),
                      ),
                      textCapitalization: TextCapitalization.characters,
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: priceCtrl,
                            keyboardType:
                                const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: InputDecoration(
                              labelText: s.tr(es: 'Precio', en: 'Price'),
                              prefixText: '\$',
                              border: const OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: stockCtrl,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            decoration: InputDecoration(
                              labelText: s.tr(
                                es: 'Inventario Inicial',
                                en: 'Initial Stock',
                              ),
                              border: const OutlineInputBorder(),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ] else ...[
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: priceCtrl,
                            keyboardType:
                                const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: InputDecoration(
                              labelText: s.tr(es: 'Precio', en: 'Price'),
                              prefixText: '\$',
                              border: const OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: variantLabelCtrl,
                            decoration: InputDecoration(
                              labelText: s.tr(
                                es: 'Etiqueta (ej. Talla)',
                                en: 'Variant Label',
                              ),
                              hintText: 'Size / Storage',
                              border: const OutlineInputBorder(),
                            ),
                            textCapitalization: TextCapitalization.words,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          s.tr(
                            es: 'Variantes y Stock',
                            en: 'Variants & Stock',
                          ),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Wrap(
                          spacing: 6,
                          children: [
                            ActionChip(
                              label: const Text('S, M, L, XL'),
                              onPressed: () {
                                setModalState(() {
                                  variantRows.clear();
                                  for (final opt in ['S', 'M', 'L', 'XL']) {
                                    variantRows.add(
                                      _VariantRowControllers(
                                        optionValue: opt,
                                        stock: '0',
                                      ),
                                    );
                                  }
                                });
                              },
                            ),
                            TextButton.icon(
                              onPressed: () {
                                setModalState(() {
                                  variantRows.add(_VariantRowControllers());
                                });
                              },
                              icon: const Icon(Icons.add, size: 16),
                              label: Text(
                                s.tr(es: 'Agregar', en: 'Add Row'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    for (int i = 0; i < variantRows.length; i++) ...[
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          children: [
                            Expanded(
                              flex: 3,
                              child: TextField(
                                controller: variantRows[i].optionCtrl,
                                decoration: InputDecoration(
                                  labelText: s.tr(
                                    es: 'Opción',
                                    en: 'Option',
                                  ),
                                  hintText: 'M / 128GB',
                                  isDense: true,
                                  border: const OutlineInputBorder(),
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              flex: 2,
                              child: TextField(
                                controller: variantRows[i].stockCtrl,
                                keyboardType: TextInputType.number,
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly,
                                ],
                                decoration: InputDecoration(
                                  labelText: s.tr(
                                    es: 'Stock',
                                    en: 'Stock',
                                  ),
                                  isDense: true,
                                  border: const OutlineInputBorder(),
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              flex: 3,
                              child: TextField(
                                controller: variantRows[i].skuCtrl,
                                decoration: InputDecoration(
                                  labelText: 'SKU',
                                  isDense: true,
                                  border: const OutlineInputBorder(),
                                ),
                                textCapitalization:
                                    TextCapitalization.characters,
                              ),
                            ),
                            if (variantRows.length > 1)
                              IconButton(
                                icon: Icon(
                                  Icons.remove_circle_outline,
                                  color: Theme.of(context).colorScheme.error,
                                  size: 20,
                                ),
                                onPressed: () {
                                  setModalState(() {
                                    variantRows.removeAt(i).dispose();
                                  });
                                },
                              ),
                          ],
                        ),
                      ),
                    ],
                  ],
                  const SizedBox(height: 12),
                  TextField(
                    controller: descCtrl,
                    maxLines: 2,
                    decoration: InputDecoration(
                      labelText: s.tr(es: 'Descripción', en: 'Description'),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      s.tr(
                        es: 'Producto Personalizable',
                        en: 'Customizable Product',
                      ),
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                    subtitle: Text(
                      s.tr(
                        es: 'Define zonas con nombre libre, foto de referencia y precio extra.',
                        en: 'Define custom areas with reference photos and optional extra pricing.',
                      ),
                      style: const TextStyle(fontSize: 12),
                    ),
                    value: isCustomizable,
                    onChanged: (val) {
                      setModalState(() {
                        isCustomizable = val;
                        if (val && zoneRows.isEmpty) {
                          zoneRows.add(_CustomizationZoneRowControllers());
                        }
                      });
                    },
                  ),
                  if (isCustomizable) ...[
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          s.tr(
                            es: 'Zonas de Personalización',
                            en: 'Customization Zones',
                          ),
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () {
                            setModalState(() {
                              zoneRows.add(_CustomizationZoneRowControllers());
                            });
                          },
                          icon: const Icon(Icons.add, size: 18),
                          label: Text(
                            s.tr(es: 'Agregar Zona', en: 'Add Zone'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    for (int zIdx = 0; zIdx < zoneRows.length; zIdx++) ...[
                      Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(
                            color: Theme.of(context)
                                .colorScheme
                                .outlineVariant,
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      s.tr(
                                        es: 'Zona ${zIdx + 1}',
                                        en: 'Zone ${zIdx + 1}',
                                      ),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(
                                      Icons.arrow_upward,
                                      size: 18,
                                    ),
                                    tooltip: s.tr(
                                      es: 'Subir',
                                      en: 'Move Up',
                                    ),
                                    onPressed: zIdx > 0
                                        ? () {
                                            setModalState(() {
                                              final moved =
                                                  zoneRows.removeAt(zIdx);
                                              zoneRows.insert(zIdx - 1, moved);
                                            });
                                          }
                                        : null,
                                  ),
                                  IconButton(
                                    icon: const Icon(
                                      Icons.arrow_downward,
                                      size: 18,
                                    ),
                                    tooltip: s.tr(
                                      es: 'Bajar',
                                      en: 'Move Down',
                                    ),
                                    onPressed: zIdx < zoneRows.length - 1
                                        ? () {
                                            setModalState(() {
                                              final moved =
                                                  zoneRows.removeAt(zIdx);
                                              zoneRows.insert(zIdx + 1, moved);
                                            });
                                          }
                                        : null,
                                  ),
                                  IconButton(
                                    icon: Icon(
                                      Icons.delete_outline,
                                      size: 18,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .error,
                                    ),
                                    tooltip: s.tr(
                                      es: 'Eliminar zona',
                                      en: 'Remove zone',
                                    ),
                                    onPressed: () {
                                      setModalState(() {
                                        zoneRows.removeAt(zIdx).dispose();
                                      });
                                    },
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              TextField(
                                controller: zoneRows[zIdx].zoneNameCtrl,
                                decoration: InputDecoration(
                                  labelText: s.tr(
                                    es: 'Nombre de Zona (o vacío = Área ${zIdx + 1})',
                                    en: 'Zone Name (blank = Area ${zIdx + 1})',
                                  ),
                                  hintText: 'Front, Back, Left Sleeve...',
                                  isDense: true,
                                  border: const OutlineInputBorder(),
                                ),
                                textCapitalization: TextCapitalization.words,
                              ),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                children: [
                                  for (final suggestion in const [
                                    'Front',
                                    'Back',
                                    'Top',
                                    'Bottom',
                                    'Left Side',
                                    'Right Side',
                                    'Inside',
                                  ])
                                    ActionChip(
                                      visualDensity: VisualDensity.compact,
                                      label: Text(
                                        suggestion,
                                        style: const TextStyle(fontSize: 11),
                                      ),
                                      onPressed: () {
                                        setModalState(() {
                                          zoneRows[zIdx].zoneNameCtrl.text =
                                              suggestion;
                                        });
                                      },
                                    ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              TextField(
                                controller: zoneRows[zIdx].helperTextCtrl,
                                decoration: InputDecoration(
                                  labelText: s.tr(
                                    es: 'Nota de ubicación (Opcional)',
                                    en: 'Placement Note (Optional)',
                                  ),
                                  hintText: 'Centered 2 inches below collar',
                                  isDense: true,
                                  border: const OutlineInputBorder(),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  if (zoneRows[zIdx].effectivePreviewImageUrl !=
                                      null) ...[
                                    ProductMediaThumbnail(
                                      mediaUrl: zoneRows[zIdx]
                                          .effectivePreviewImageUrl,
                                      mediaType: 'image',
                                      width: 44,
                                      height: 44,
                                      borderRadius: 8,
                                      iconSize: 20,
                                    ),
                                    const SizedBox(width: 8),
                                  ],
                                  OutlinedButton.icon(
                                    onPressed: () async {
                                      try {
                                        final XFile? file =
                                            await picker.pickImage(
                                          source: ImageSource.gallery,
                                          maxWidth: 900,
                                          maxHeight: 900,
                                          imageQuality: 78,
                                        );
                                        if (file == null) return;
                                        final bytes = await file.readAsBytes();
                                        final encoded = base64Encode(bytes);
                                        setModalState(() {
                                          zoneRows[zIdx].pickedPhotoUri =
                                              'data:image/jpeg;base64,$encoded';
                                          zoneRows[zIdx].previewUrlCtrl.clear();
                                        });
                                      } catch (_) {
                                        // Ignore picker cancel/failure
                                      }
                                    },
                                    icon: const Icon(
                                      Icons.add_photo_alternate_outlined,
                                      size: 16,
                                    ),
                                    label: Text(
                                      s.tr(
                                        es: 'Subir Foto de Zona',
                                        en: 'Upload Zone Photo',
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              TextField(
                                controller: zoneRows[zIdx].previewUrlCtrl,
                                onChanged: (val) {
                                  if (val.trim().isNotEmpty) {
                                    setModalState(() {
                                      zoneRows[zIdx].pickedPhotoUri = null;
                                    });
                                  }
                                },
                                decoration: InputDecoration(
                                  labelText: s.tr(
                                    es: 'URL de Foto de Referencia (Opcional)',
                                    en: 'Zone Photo URL (Optional)',
                                  ),
                                  isDense: true,
                                  border: const OutlineInputBorder(),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 4,
                                runSpacing: 0,
                                children: [
                                  SizedBox(
                                    width: 145,
                                    child: CheckboxListTile(
                                      dense: true,
                                      contentPadding: EdgeInsets.zero,
                                      controlAffinity:
                                          ListTileControlAffinity.leading,
                                      title: Text(
                                        s.tr(es: 'Texto', en: 'Allow Text'),
                                        style: const TextStyle(fontSize: 12),
                                      ),
                                      value: zoneRows[zIdx].allowText,
                                      onChanged: (v) => setModalState(
                                        () => zoneRows[zIdx].allowText =
                                            v ?? true,
                                      ),
                                    ),
                                  ),
                                  SizedBox(
                                    width: 145,
                                    child: CheckboxListTile(
                                      dense: true,
                                      contentPadding: EdgeInsets.zero,
                                      controlAffinity:
                                          ListTileControlAffinity.leading,
                                      title: Text(
                                        s.tr(es: 'Imagen', en: 'Allow Image'),
                                        style: const TextStyle(fontSize: 12),
                                      ),
                                      value: zoneRows[zIdx].allowImage,
                                      onChanged: (v) => setModalState(
                                        () => zoneRows[zIdx].allowImage =
                                            v ?? false,
                                      ),
                                    ),
                                  ),
                                  SizedBox(
                                    width: 145,
                                    child: CheckboxListTile(
                                      dense: true,
                                      contentPadding: EdgeInsets.zero,
                                      controlAffinity:
                                          ListTileControlAffinity.leading,
                                      title: Text(
                                        s.tr(es: 'Color', en: 'Allow Color'),
                                        style: const TextStyle(fontSize: 12),
                                      ),
                                      value: zoneRows[zIdx].allowColor,
                                      onChanged: (v) => setModalState(
                                        () => zoneRows[zIdx].allowColor =
                                            v ?? false,
                                      ),
                                    ),
                                  ),
                                  SizedBox(
                                    width: 145,
                                    child: CheckboxListTile(
                                      dense: true,
                                      contentPadding: EdgeInsets.zero,
                                      controlAffinity:
                                          ListTileControlAffinity.leading,
                                      title: Text(
                                        s.tr(es: 'Obligatoria', en: 'Required'),
                                        style: const TextStyle(fontSize: 12),
                                      ),
                                      value: zoneRows[zIdx].isRequired,
                                      onChanged: (v) => setModalState(
                                        () => zoneRows[zIdx].isRequired =
                                            v ?? false,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  if (zoneRows[zIdx].allowText) ...[
                                    Expanded(
                                      child: TextField(
                                        controller:
                                            zoneRows[zIdx].maxTextLengthCtrl,
                                        keyboardType: TextInputType.number,
                                        inputFormatters: [
                                          FilteringTextInputFormatter
                                              .digitsOnly,
                                        ],
                                        decoration: InputDecoration(
                                          labelText: s.tr(
                                            es: 'Máx. caracteres',
                                            en: 'Max Text Length',
                                          ),
                                          isDense: true,
                                          border: const OutlineInputBorder(),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                  ],
                                  Expanded(
                                    child: TextField(
                                      controller: zoneRows[zIdx].extraPriceCtrl,
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                      decoration: InputDecoration(
                                        labelText: s.tr(
                                          es: 'Precio Extra',
                                          en: 'Extra Price',
                                        ),
                                        prefixText: '\$',
                                        isDense: true,
                                        border: const OutlineInputBorder(),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    onPressed: () async {
                      final title = titleCtrl.text.trim();
                      final sku = skuCtrl.text.trim();
                      final price =
                          double.tryParse(priceCtrl.text.trim()) ?? 0.0;
                      final stock = int.tryParse(stockCtrl.text.trim()) ?? 0;
                      final desc = descCtrl.text.trim();

                      if (title.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              s.tr(
                                es: 'Por favor ingresa el nombre del producto o prenda.',
                                en: 'Please enter the product or clothing title.',
                              ),
                            ),
                          ),
                        );
                        return;
                      }

                      final List<ProductVariantInput> variantInputs = [];
                      if (!isSingleItem) {
                        for (final row in variantRows) {
                          final opt = row.optionCtrl.text.trim();
                          if (opt.isEmpty) continue;
                          final rowStock =
                              int.tryParse(row.stockCtrl.text.trim()) ?? 0;
                          final rowSku = row.skuCtrl.text.trim();
                          variantInputs.add(
                            ProductVariantInput(
                              id: row.id,
                              optionValue: opt,
                              stockCount: rowStock,
                              sku: rowSku,
                            ),
                          );
                        }
                        if (variantInputs.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                s.tr(
                                  es: 'Agrega al menos una variante con nombre.',
                                  en: 'Add at least one variant with an option name.',
                                ),
                              ),
                            ),
                          );
                          return;
                        }
                      }

                      final effectiveStock = isSingleItem
                          ? (stock > 0 ? stock : 1)
                          : variantInputs.fold<int>(
                              0,
                              (a, v) => a + v.stockCount,
                            );
                      final effectiveStoreId =
                          existingProduct?.storeId ?? 'store_default';
                      final effectiveVariantLabel = isSingleItem
                          ? null
                          : (variantLabelCtrl.text.trim().isEmpty
                              ? 'Option'
                              : variantLabelCtrl.text.trim());

                      final List<CustomizationZoneSpec> zoneSpecs = [];
                      if (isCustomizable) {
                        for (int i = 0; i < zoneRows.length; i++) {
                          final row = zoneRows[i];
                          final rawName = row.zoneNameCtrl.text.trim();
                          final resolvedName =
                              rawName.isNotEmpty ? rawName : 'Area ${i + 1}';
                          final helper = row.helperTextCtrl.text.trim();
                          final maxLen = int.tryParse(
                            row.maxTextLengthCtrl.text.trim(),
                          );
                          final extraPrice = double.tryParse(
                                row.extraPriceCtrl.text.trim(),
                              ) ??
                              0.0;
                          zoneSpecs.add(
                            CustomizationZoneSpec(
                              id: row.id,
                              zoneName: resolvedName,
                              helperText: helper.isEmpty ? null : helper,
                              previewImageUrl: row.effectivePreviewImageUrl,
                              displayOrder: i,
                              allowText: row.allowText,
                              allowImage: row.allowImage,
                              allowColor: row.allowColor,
                              maxTextLength: row.allowText ? maxLen : null,
                              extraPrice: extraPrice,
                              isRequired: row.isRequired,
                            ),
                          );
                        }
                      }

                      if (existingProduct == null) {
                        await ref
                            .read(inventoryNotifierProvider.notifier)
                            .addNewProduct(
                              storeId: effectiveStoreId,
                              title: title,
                              category: selectedCategory,
                              sku: sku.isEmpty ? null : sku,
                              price: price,
                              stockCount: effectiveStock,
                              description: desc.isEmpty ? null : desc,
                              variantLabel: effectiveVariantLabel,
                              isSingleItem: isSingleItem,
                              isCustomizable:
                                  isCustomizable && zoneSpecs.isNotEmpty,
                              customizationZones: zoneSpecs,
                              mediaUrl: effectiveMediaUrl,
                              mediaType: selectedMediaType,
                              variants: isSingleItem ? null : variantInputs,
                            );
                      } else {
                        await ref
                            .read(inventoryNotifierProvider.notifier)
                            .updateProductWithVariants(
                              productId: existingProduct.id,
                              storeId: effectiveStoreId,
                              title: title,
                              category: selectedCategory,
                              price: price,
                              stockCount: effectiveStock,
                              description: desc.isEmpty ? null : desc,
                              variantLabel: effectiveVariantLabel,
                              isSingleItem: isSingleItem,
                              isCustomizable:
                                  isCustomizable && zoneSpecs.isNotEmpty,
                              customizationZones: zoneSpecs,
                              mediaUrl: effectiveMediaUrl,
                              mediaType: selectedMediaType,
                              variants: isSingleItem
                                  ? [
                                      ProductVariantInput(
                                        id: (existing!.isSingleItem &&
                                                existing.variants.isNotEmpty)
                                            ? existing.variants.first.id
                                            : null,
                                        optionValue: 'Standard',
                                        stockCount: effectiveStock,
                                        sku: sku,
                                      ),
                                    ]
                                  : variantInputs,
                            );
                      }

                      if (!context.mounted) return;
                      Navigator.pop(context);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            existingProduct == null
                                ? s.tr(
                                    es: '¡$title agregado al catálogo de tu tienda!',
                                    en: '$title added to your store catalog!',
                                  )
                                : s.tr(
                                    es: '¡$title actualizado!',
                                    en: '$title updated!',
                                  ),
                          ),
                          backgroundColor: Colors.green,
                        ),
                      );
                    },
                    icon: Icon(
                      existingProduct == null ? Icons.add : Icons.save_outlined,
                    ),
                    label: Text(
                      existingProduct == null
                          ? s.tr(es: 'Guardar Producto', en: 'Save Product')
                          : s.tr(
                              es: 'Actualizar Producto',
                              en: 'Update Product',
                            ),
                    ),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                  ),
              const SizedBox(height: 24),
            ],
          ),
        );
          },
        );
      },
    );
  }

  void _showInviteTeamModal(BuildContext context, AppStrings s) {
    final nameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final storeIdCtrl = TextEditingController(text: 'store_default');
    String selectedRole = 'Manager';

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            return AlertDialog(
              title: Text(
                s.tr(
                  es: 'Invitar Miembro del Equipo',
                  en: 'Invite Team Member',
                ),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: nameCtrl,
                      decoration: InputDecoration(
                        labelText: s.tr(
                          es: 'Nombre Completo',
                          en: 'Full Name',
                        ),
                        border: const OutlineInputBorder(),
                      ),
                      textCapitalization: TextCapitalization.words,
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: emailCtrl,
                      keyboardType: TextInputType.emailAddress,
                      decoration: InputDecoration(
                        labelText: s.tr(
                          es: 'Correo de Trabajo',
                          en: 'Work Email',
                        ),
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: storeIdCtrl,
                      decoration: InputDecoration(
                        labelText: s.tr(
                          es: 'ID de Tienda (storeId)',
                          en: 'Store ID',
                        ),
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: selectedRole,
                      decoration: InputDecoration(
                        labelText: s.tr(es: 'Rol', en: 'Role'),
                        border: const OutlineInputBorder(),
                      ),
                      items: [
                        DropdownMenuItem(
                          value: 'Manager',
                          child: Text(s.tr(es: 'Gerente', en: 'Manager')),
                        ),
                        DropdownMenuItem(
                          value: 'Warehouse Worker',
                          child: Text(
                            s.tr(
                              es: 'Operador de Almacén',
                              en: 'Warehouse Worker',
                            ),
                          ),
                        ),
                        DropdownMenuItem(
                          value: 'Worker',
                          child: Text(
                            s.tr(
                              es: 'Trabajador de Piso (Worker)',
                              en: 'Worker',
                            ),
                          ),
                        ),
                        DropdownMenuItem(
                          value: 'Driver',
                          child: Text(s.tr(es: 'Conductor', en: 'Driver')),
                        ),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          setStateDialog(() => selectedRole = val);
                        }
                      },
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.blue.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: Colors.blue.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.info_outline,
                            color: Colors.blue,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              s.tr(
                                es: 'El colaborador recibirá un correo con su contraseña temporal de acceso.',
                                en: 'The employee will receive an email with their temporary sign-in password.',
                              ),
                              style: TextStyle(
                                color: Colors.blue.shade900,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(s.tr(es: 'Cancelar', en: 'Cancel')),
                ),
                FilledButton(
                  onPressed: () async {
                    final name = nameCtrl.text.trim();
                    final email = emailCtrl.text.trim();
                    final storeId = storeIdCtrl.text.trim().isEmpty
                        ? 'store_default'
                        : storeIdCtrl.text.trim();
                    if (name.isEmpty || email.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            s.tr(
                              es: 'Por favor ingresa nombre y correo.',
                              en: 'Please enter both name and email.',
                            ),
                          ),
                        ),
                      );
                      return;
                    }
                    Navigator.pop(context);
                    await ref.read(teamMembersProvider.notifier).inviteMember(
                          name: name,
                          email: email,
                          role: selectedRole,
                          storeId: storeId,
                        );
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            s.tr(
                              es: 'Correo de invitación enviado a $email con credenciales temporales.',
                              en: 'Invitation email sent to $email with temporary sign-in credentials.',
                            ),
                          ),
                          backgroundColor: Colors.green,
                        ),
                      );
                    }
                  },
                  child: Text(
                    s.tr(es: 'Enviar Invitación', en: 'Send Invite'),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final productsAsync = ref.watch(inventoryNotifierProvider);
    final productsWithVariants =
        ref.watch(productsWithVariantsProvider).valueOrNull ?? const [];
    final mediaMap =
        ref.watch(productMediaMapProvider).valueOrNull ?? const {};
    final lowStock = ref.watch(lowStockProductsProvider);
    final ordersAsync = ref.watch(orderNotifierProvider);
    final teamMembers = ref.watch(teamMembersProvider);
    final s = ref.watch(appStringsProvider);
    final theme = Theme.of(context);

    double totalValuation = 0.0;
    int activeSkus = 0;
    if (productsAsync.valueOrNull != null) {
      activeSkus = productsAsync.valueOrNull!.length;
      for (final p in productsAsync.valueOrNull!) {
        totalValuation += (p.price * p.stockCount);
      }
    }

    final pendingDeliveries = ordersAsync.valueOrNull?.length ?? 0;
    final unreadMessages = ref.watch(unreadChatCountProvider);
    final storeProfile = ref.watch(storeProfileProvider);

    void openStoreMessages() {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => const ChatInboxScreen(overrideRole: UserRole.admin),
        ),
      );
    }

    void openSettings() {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => const SettingsScreen(),
        ),
      );
    }

    return Scaffold(
      backgroundColor: theme.colorScheme.surfaceContainerLowest,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              s.tr(es: 'Panel de Administración', en: 'Admin Dashboard'),
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            ),
            if (storeProfile.hasCustomStoreName)
              Text(
                storeProfile.storeName,
                style: const TextStyle(fontSize: 12, color: Colors.white70),
              ),
          ],
        ),
        backgroundColor: Colors.deepPurple.shade900,
        foregroundColor: Colors.white,
        actions: [
          const LanguageToggleButton(lightForeground: true),
          IconButton(
            tooltip: s.tr(
              es: 'Ver Tienda como Cliente',
              en: 'View Customer Storefront',
            ),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const CustomerStorefrontScreen(),
                ),
              );
            },
            icon: const Icon(Icons.shopping_bag_outlined),
          ),
          IconButton(
            tooltip: s.tr(es: 'Mensajes de la Tienda', en: 'Store Messages'),
            onPressed: openStoreMessages,
            icon: Badge(
              isLabelVisible: unreadMessages > 0,
              label: Text('$unreadMessages'),
              child: const Icon(Icons.forum_outlined),
            ),
          ),
          IconButton(
            tooltip: s.tr(es: 'Configuración y Tienda', en: 'Settings & Store'),
            onPressed: openSettings,
            icon: const Icon(Icons.settings_outlined),
          ),
          const SizedBox(width: 8),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: openStoreMessages,
        backgroundColor: Colors.deepPurple.shade800,
        foregroundColor: Colors.white,
        icon: Badge(
          isLabelVisible: unreadMessages > 0,
          label: Text('$unreadMessages'),
          child: const Icon(Icons.chat_bubble_outline),
        ),
        label: Text(
          s.tr(es: 'Mensajes de Tienda', en: 'Store Messages'),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Store Profile & Quick Navigation Card
            Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(
                  color: Colors.deepPurple.withValues(alpha: 0.25),
                ),
              ),
              color: Colors.deepPurple.withValues(alpha: 0.05),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 22,
                          backgroundColor: Colors.deepPurple.shade800,
                          child: const Icon(
                            Icons.storefront,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                storeProfile.hasCustomStoreName
                                    ? storeProfile.storeName
                                    : s.tr(
                                        es: 'Mi Tienda en QuickStock',
                                        en: 'My QuickStock Store',
                                      ),
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                storeProfile.hasBusinessAddress
                                    ? '📍 ${storeProfile.businessAddress}'
                                    : s.tr(
                                        es: 'Toca "Editar Tienda" para agregar nombre y dirección pública',
                                        en: 'Tap "Edit Store" to set your public store name & address',
                                      ),
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey.shade700,
                                ),
                              ),
                              if (storeProfile.ownerName.isNotEmpty ||
                                  storeProfile.ownerEmail.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Text(
                                    [
                                      if (storeProfile.ownerName.isNotEmpty)
                                        storeProfile.ownerName,
                                      if (storeProfile.ownerEmail.isNotEmpty)
                                        storeProfile.ownerEmail,
                                    ].join(' • '),
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: Colors.deepPurple.shade700,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: openSettings,
                          icon: const Icon(Icons.edit_outlined, size: 16),
                          label: Text(
                            s.tr(es: 'Editar Tienda', en: 'Edit Store'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    const Divider(height: 1),
                    const SizedBox(height: 10),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          FilledButton.icon(
                            onPressed: () => _showAddProductModal(context, s),
                            icon: const Icon(Icons.add_box_outlined, size: 16),
                            label: Text(
                              s.tr(
                                es: 'Publicar Prenda / Producto',
                                en: 'Post Clothing / Item',
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilledButton.tonalIcon(
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) =>
                                      const CustomerStorefrontScreen(),
                                ),
                              );
                            },
                            icon: const Icon(
                              Icons.visibility_outlined,
                              size: 16,
                            ),
                            label: Text(
                              s.tr(
                                es: 'Ver Tienda Pública',
                                en: 'View Public Storefront',
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilledButton.tonalIcon(
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => const WorkerFloorScreen(),
                                ),
                              );
                            },
                            icon: const Icon(
                              Icons.warehouse_outlined,
                              size: 16,
                            ),
                            label: Text(
                              s.tr(
                                es: 'Inventario y Tallas',
                                en: 'Inventory & Sizes',
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilledButton.tonalIcon(
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) =>
                                      const DriverDashboardScreen(),
                                ),
                              );
                            },
                            icon: const Icon(
                              Icons.local_shipping_outlined,
                              size: 16,
                            ),
                            label: Text(
                              s.tr(
                                es: 'Panel de Entregas',
                                en: 'Deliveries View',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              s.tr(es: 'Métricas del Negocio', en: 'Business Metrics'),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            GridView.count(
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              childAspectRatio: 1.5,
              children: [
                _buildMetricCard(
                  context,
                  s.tr(es: 'Valoración Total', en: 'Total Valuation'),
                  '\$${totalValuation.toStringAsFixed(2)}',
                  Icons.attach_money,
                  Colors.green,
                ),
                _buildMetricCard(
                  context,
                  s.tr(es: 'SKUs Activos', en: 'Active SKUs'),
                  '$activeSkus',
                  Icons.inventory,
                  Colors.blue,
                ),
                _buildMetricCard(
                  context,
                  s.tr(es: 'Stock Bajo', en: 'Low Stock Items'),
                  '${lowStock.length}',
                  Icons.warning_amber_rounded,
                  Colors.orange,
                ),
                _buildMetricCard(
                  context,
                  s.tr(es: 'Entregas Pendientes', en: 'Pending Deliveries'),
                  '$pendingDeliveries',
                  Icons.local_shipping,
                  Colors.purple,
                ),
              ],
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  s.tr(es: 'Gestión de Catálogo', en: 'Catalog Management'),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                TextButton.icon(
                  onPressed: () => _showAddProductModal(context, s),
                  icon: const Icon(Icons.add),
                  label: Text(
                    s.tr(es: 'Agregar Producto', en: 'Add Product'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Card(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primaryContainer,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        Icons.inventory_2,
                        color: theme.colorScheme.onPrimaryContainer,
                      ),
                    ),
                    title: Text(
                      s.tr(
                        es: 'Ver Catálogo Completo',
                        en: 'View Full Catalog',
                      ),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      s.tr(
                        es: '$activeSkus artículos registrados en base de datos',
                        en: '$activeSkus items tracked in database',
                      ),
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => _AdminFullCatalogScreen(
                            onAddProduct: (ctx) =>
                                _showAddProductModal(ctx, s),
                            onEditProduct: (ctx, item) =>
                                _showAddProductModal(ctx, s, existing: item),
                          ),
                        ),
                      );
                    },
                  ),
                  if (productsWithVariants.isNotEmpty) ...[
                    const Divider(height: 1),
                    ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: productsWithVariants.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (context, idx) {
                        final item = productsWithVariants[idx];
                        final product = item.product;
                        final media = mediaMap[product.id];
                        final displayCategory =
                            s.translateCategory(product.category);
                        final variantSummary = item.isSingleItem
                            ? displayCategory
                            : '$displayCategory • ${item.variants.length} ${item.effectiveVariantLabel}';
                        return ListTile(
                          leading: ProductMediaThumbnail(
                            mediaUrl: media?.mediaUrl,
                            mediaType: media?.mediaType ?? 'image',
                            width: 44,
                            height: 44,
                            borderRadius: 8,
                            iconSize: 22,
                          ),
                          title: Text(
                            product.title,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            '\$${product.price.toStringAsFixed(2)} • ${item.totalStock} ${s.tr(es: "en stock", en: "in stock")} • $variantSummary',
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: Icon(
                                  Icons.edit_outlined,
                                  color: theme.colorScheme.primary,
                                  size: 20,
                                ),
                                tooltip: s.tr(
                                  es: 'Editar producto',
                                  en: 'Edit product',
                                ),
                                onPressed: () => _showAddProductModal(
                                  context,
                                  s,
                                  existing: item,
                                ),
                              ),
                              IconButton(
                                icon: Icon(
                                  Icons.delete_outline,
                                  color: theme.colorScheme.error,
                                  size: 20,
                                ),
                                tooltip: s.tr(
                                  es: 'Eliminar producto',
                                  en: 'Delete product',
                                ),
                                onPressed: () {
                                  ref
                                      .read(inventoryNotifierProvider.notifier)
                                      .deleteProduct(product.id);
                                },
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  s.tr(es: 'Gestión de Equipo', en: 'Team Management'),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                TextButton.icon(
                  onPressed: () => _showInviteTeamModal(context, s),
                  icon: const Icon(Icons.person_add),
                  label: Text(
                    s.tr(es: 'Invitar Miembro', en: 'Invite Member'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Card(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              child: teamMembers.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        children: [
                          Icon(
                            Icons.groups_outlined,
                            size: 36,
                            color: Colors.grey.shade500,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            s.tr(
                              es: 'Aún no has invitado colaboradores a tu equipo.',
                              en: 'No team members invited yet.',
                            ),
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.grey.shade700),
                          ),
                        ],
                      ),
                    )
                  : ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: teamMembers.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        return _buildTeamMemberTile(teamMembers[index], s);
                      },
                    ),
            ),
            const SizedBox(height: 88),
          ],
        ),
      ),
    );
  }

  Widget _buildMetricCard(
    BuildContext context,
    String title,
    String value,
    IconData icon,
    Color color,
  ) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: color.withValues(alpha: 0.3), width: 1.5),
      ),
      color: color.withValues(alpha: 0.05),
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              children: [
                Icon(icon, size: 20, color: color),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: color.withValues(alpha: 0.8),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const Spacer(),
            Text(
              value,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTeamMemberTile(TeamMember member, AppStrings s) {
    final roleColor = switch (member.role.toLowerCase()) {
      'manager' => Colors.deepPurple,
      'driver' => Colors.green,
      'warehouse worker' || 'worker' => Colors.orange,
      _ => Colors.blue,
    };

    final isPending = member.status == TeamMemberStatus.pendingInvite;

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      leading: CircleAvatar(
        backgroundColor: roleColor.withValues(alpha: 0.1),
        child: Text(
          member.name.isNotEmpty ? member.name[0].toUpperCase() : '?',
          style: TextStyle(color: roleColor, fontWeight: FontWeight.bold),
        ),
      ),
      title: Text(
        member.name,
        style: const TextStyle(fontWeight: FontWeight.bold),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 2),
          Text(
            '${member.email} • ${isPending ? s.tr(es: "Invitado", en: "Invited") : s.tr(es: "Activo", en: "Active")}',
            style: TextStyle(
              color: isPending ? Colors.amber.shade900 : Colors.grey.shade600,
              fontSize: 12,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 2,
                ),
                decoration: BoxDecoration(
                  color: roleColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  s.translateTeamRole(member.role),
                  style: TextStyle(
                    color: roleColor,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              if (isPending)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.amber.shade100,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.amber.shade400),
                  ),
                  child: Text(
                    s.tr(es: 'Invitación Pendiente', en: 'Pending Invite'),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: Colors.amber.shade900,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
      trailing: IconButton(
        icon: const Icon(Icons.close, size: 18, color: Colors.grey),
        tooltip: s.tr(es: 'Eliminar miembro', en: 'Remove member'),
        onPressed: () {
          ref.read(teamMembersProvider.notifier).removeMember(member.id);
        },
      ),
    );
  }
}

class _AdminFullCatalogScreen extends ConsumerStatefulWidget {
  const _AdminFullCatalogScreen({
    required this.onAddProduct,
    required this.onEditProduct,
  });

  final void Function(BuildContext context) onAddProduct;
  final void Function(BuildContext context, ProductWithVariants item)
      onEditProduct;

  @override
  ConsumerState<_AdminFullCatalogScreen> createState() =>
      _AdminFullCatalogScreenState();
}

class _AdminFullCatalogScreenState
    extends ConsumerState<_AdminFullCatalogScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';
  String _selectedCategory = 'All';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(appStringsProvider);
    final theme = Theme.of(context);
    final items = ref.watch(productsWithVariantsProvider).valueOrNull ?? const [];
    final mediaMap =
        ref.watch(productMediaMapProvider).valueOrNull ?? const {};

    final categories = <String>{
      'All',
      ...items.map((e) => e.product.category),
    }.toList();

    final filtered = items.where((item) {
      if (_selectedCategory != 'All' &&
          item.product.category != _selectedCategory) {
        return false;
      }
      if (_query.isEmpty) return true;
      final q = _query.toLowerCase();
      return item.product.title.toLowerCase().contains(q) ||
          item.product.category.toLowerCase().contains(q) ||
          item.variants.any(
            (v) =>
                v.optionValue.toLowerCase().contains(q) ||
                v.sku.toLowerCase().contains(q),
          );
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(
          s.tr(es: 'Catálogo Completo', en: 'Full Catalog'),
        ),
        backgroundColor: Colors.deepPurple.shade900,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: s.tr(es: 'Agregar Producto', en: 'Add Product'),
            onPressed: () => widget.onAddProduct(context),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (val) => setState(() => _query = val.trim()),
              decoration: InputDecoration(
                hintText: s.tr(
                  es: 'Buscar por nombre, categoría o SKU...',
                  en: 'Search by title, category, or SKU...',
                ),
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _query.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() => _query = '');
                        },
                      )
                    : null,
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
          if (categories.length > 1)
            SizedBox(
              height: 44,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                scrollDirection: Axis.horizontal,
                itemCount: categories.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, idx) {
                  final cat = categories[idx];
                  final label = cat == 'All'
                      ? s.tr(es: 'Todos', en: 'All')
                      : s.translateCategory(cat);
                  return ChoiceChip(
                    label: Text(label),
                    selected: _selectedCategory == cat,
                    onSelected: (_) => setState(() => _selectedCategory = cat),
                  );
                },
              ),
            ),
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Text(
                      s.tr(
                        es: 'No hay productos en el catálogo.',
                        en: 'No products found in catalog.',
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, idx) {
                      final item = filtered[idx];
                      final product = item.product;
                      final media = mediaMap[product.id];
                      return Card(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  ProductMediaThumbnail(
                                    mediaUrl: media?.mediaUrl,
                                    mediaType: media?.mediaType ?? 'image',
                                    width: 52,
                                    height: 52,
                                    borderRadius: 8,
                                    iconSize: 24,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          product.title,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 16,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '${s.translateCategory(product.category)} • \$${product.price.toStringAsFixed(2)} • ${item.totalStock} ${s.tr(es: "en stock", en: "in stock")}',
                                          style: TextStyle(
                                            color: theme
                                                .colorScheme.onSurfaceVariant,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    icon: Icon(
                                      Icons.edit_outlined,
                                      color: theme.colorScheme.primary,
                                    ),
                                    tooltip: s.tr(
                                      es: 'Editar producto',
                                      en: 'Edit product',
                                    ),
                                    onPressed: () =>
                                        widget.onEditProduct(context, item),
                                  ),
                                  IconButton(
                                    icon: Icon(
                                      Icons.delete_outline,
                                      color: theme.colorScheme.error,
                                    ),
                                    tooltip: s.tr(
                                      es: 'Eliminar producto',
                                      en: 'Delete product',
                                    ),
                                    onPressed: () {
                                      ref
                                          .read(
                                            inventoryNotifierProvider.notifier,
                                          )
                                          .deleteProduct(product.id);
                                    },
                                  ),
                                ],
                              ),
                              if (!item.isSingleItem &&
                                  item.variants.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: [
                                    for (final v in item.variants)
                                      Chip(
                                        visualDensity: VisualDensity.compact,
                                        label: Text(
                                          '${v.optionValue}: ${v.stockCount}',
                                          style: const TextStyle(fontSize: 12),
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => widget.onAddProduct(context),
        icon: const Icon(Icons.add),
        label: Text(s.tr(es: 'Agregar Producto', en: 'Add Product')),
      ),
    );
  }
}
