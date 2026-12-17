import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class SamsungPayBridge {
  SamsungPayBridge._();

  static const String channelName = 'com.company.kinetic/payments/samsung_pay';
  static const MethodChannel _channel = MethodChannel(channelName);

  static Future<bool> isAvailable() async {
    if (kIsWeb || !Platform.isAndroid) {
      return false;
    }
    try {
      final result = await _channel.invokeMethod<bool>('isAvailable');
      return result ?? false;
    } on PlatformException {
      return false;
    }
  }

  static Future<String?> startPayment({
    required String paymentId,
    required double amount,
    Map<String, dynamic>? sessionData,
  }) async {
    final result = await _channel.invokeMapMethod<String, dynamic>(
      'startPayment',
      {
        'paymentId': paymentId,
        'amount': amount,
        'sessionData': sessionData ?? const <String, dynamic>{},
      },
    );
    return result?['providerPaymentId']?.toString();
  }
}
