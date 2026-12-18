import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:quickstock/core/database/app_database.dart';

/// Domain specification for a store-defined customizable area on a product.
class CustomizationZoneSpec {
  const CustomizationZoneSpec({
    required this.id,
    required this.zoneName,
    this.helperText,
    this.previewImageUrl,
    this.displayOrder = 0,
    this.allowText = true,
    this.allowImage = false,
    this.allowColor = false,
    this.maxTextLength,
    this.extraPrice = 0.0,
    this.isRequired = false,
  });

  final String id;
  final String zoneName;
  final String? helperText;
  final String? previewImageUrl;
  final int displayOrder;
  final bool allowText;
  final bool allowImage;
  final bool allowColor;
  final int? maxTextLength;
  final double extraPrice;
  final bool isRequired;

  factory CustomizationZoneSpec.fromDrift(CustomizationZone row) {
    return CustomizationZoneSpec(
      id: row.id,
      zoneName: row.zoneName,
      helperText: row.helperText,
      previewImageUrl: row.previewImageUrl,
      displayOrder: row.displayOrder,
      allowText: row.allowText,
      allowImage: row.allowImage,
      allowColor: row.allowColor,
      maxTextLength: row.maxTextLength,
      extraPrice: row.extraPrice,
      isRequired: row.isRequired,
    );
  }

  factory CustomizationZoneSpec.fromJson(Map<String, dynamic> json) {
    return CustomizationZoneSpec(
      id: json['id'] as String? ?? '',
      zoneName: json['zoneName'] as String? ?? '',
      helperText: json['helperText'] as String?,
      previewImageUrl: json['previewImageUrl'] as String?,
      displayOrder: (json['displayOrder'] as num?)?.toInt() ?? 0,
      allowText: json['allowText'] as bool? ?? true,
      allowImage: json['allowImage'] as bool? ?? false,
      allowColor: json['allowColor'] as bool? ?? false,
      maxTextLength: (json['maxTextLength'] as num?)?.toInt(),
      extraPrice: (json['extraPrice'] as num?)?.toDouble() ?? 0.0,
      isRequired: json['isRequired'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'zoneName': zoneName,
      if (helperText != null) 'helperText': helperText,
      if (previewImageUrl != null) 'previewImageUrl': previewImageUrl,
      'displayOrder': displayOrder,
      'allowText': allowText,
      'allowImage': allowImage,
      'allowColor': allowColor,
      if (maxTextLength != null) 'maxTextLength': maxTextLength,
      'extraPrice': extraPrice,
      'isRequired': isRequired,
    };
  }

  CustomizationZonesCompanion toCompanion({required String productId}) {
    return CustomizationZonesCompanion.insert(
      id: id,
      productId: productId,
      zoneName: zoneName,
      helperText: helperText != null && helperText!.trim().isNotEmpty
          ? Value(helperText!.trim())
          : const Value.absent(),
      previewImageUrl:
          previewImageUrl != null && previewImageUrl!.trim().isNotEmpty
              ? Value(previewImageUrl!.trim())
              : const Value.absent(),
      displayOrder: Value(displayOrder),
      allowText: Value(allowText),
      allowImage: Value(allowImage),
      allowColor: Value(allowColor),
      maxTextLength: maxTextLength != null
          ? Value(maxTextLength)
          : const Value.absent(),
      extraPrice: Value(extraPrice),
      isRequired: Value(isRequired),
    );
  }
}

/// Customer-entered customization values for a single [CustomizationZoneSpec].
class SelectedZoneCustomization {
  const SelectedZoneCustomization({
    required this.zoneId,
    required this.zoneName,
    this.textValue,
    this.imageUrl,
    this.colorHex,
    this.extraPrice = 0.0,
  });

  final String zoneId;
  final String zoneName;
  final String? textValue;
  final String? imageUrl;
  final String? colorHex;
  final double extraPrice;

  bool get hasValue =>
      (textValue != null && textValue!.trim().isNotEmpty) ||
      (imageUrl != null && imageUrl!.trim().isNotEmpty) ||
      (colorHex != null && colorHex!.trim().isNotEmpty);

  factory SelectedZoneCustomization.fromJson(Map<String, dynamic> json) {
    return SelectedZoneCustomization(
      zoneId: json['zoneId'] as String? ?? '',
      zoneName: json['zoneName'] as String? ?? '',
      textValue: json['textValue'] as String?,
      imageUrl: json['imageUrl'] as String?,
      colorHex: json['colorHex'] as String?,
      extraPrice: (json['extraPrice'] as num?)?.toDouble() ?? 0.0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'zoneId': zoneId,
      'zoneName': zoneName,
      if (textValue != null && textValue!.trim().isNotEmpty)
        'textValue': textValue!.trim(),
      if (imageUrl != null && imageUrl!.trim().isNotEmpty)
        'imageUrl': imageUrl!.trim(),
      if (colorHex != null && colorHex!.trim().isNotEmpty)
        'colorHex': colorHex!.trim(),
      'extraPrice': extraPrice,
    };
  }

  static String? encodeList(List<SelectedZoneCustomization> items) {
    final active = items.where((item) => item.hasValue).toList();
    if (active.isEmpty) return null;
    return jsonEncode(active.map((item) => item.toJson()).toList());
  }

  static List<SelectedZoneCustomization> decodeList(String? rawJson) {
    if (rawJson == null || rawJson.trim().isEmpty) return const [];
    try {
      final decoded = jsonDecode(rawJson) as List<dynamic>;
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(SelectedZoneCustomization.fromJson)
          .toList();
    } catch (_) {
      return const [];
    }
  }
}
