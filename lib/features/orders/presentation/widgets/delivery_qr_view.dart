import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:quickstock/core/l10n/app_localizations.dart';

class DeliveryQrView extends ConsumerWidget {
  const DeliveryQrView({
    super.key,
    required this.orderId,
    required this.deliveryToken,
    this.size = 220.0,
  });

  final String orderId;
  final String deliveryToken;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final payload = jsonEncode({'orderId': orderId, 'token': deliveryToken});
    final s = ref.watch(appStringsProvider);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.all(16.0),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16.0),
            border: Border.all(
              color: Colors.grey.shade300,
              width: 1.0,
            ),
          ),
          child: QrImageView(
            data: payload,
            version: QrVersions.auto,
            size: size,
            errorCorrectionLevel: QrErrorCorrectLevel.M,
          ),
        ),
        const SizedBox(height: 16.0),
        Text(
          s.tr(es: 'Código: $deliveryToken', en: 'Token: $deliveryToken'),
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            fontFamily: 'monospace',
            fontSize: 16.0,
          ),
        ),
      ],
    );
  }
}
