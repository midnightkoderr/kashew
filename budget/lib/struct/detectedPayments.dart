import 'dart:convert';
import 'package:budget/functions.dart';
import 'package:flutter/services.dart';

// Payments found in notifications that still have to be added or dismissed.
// The native side finds and stores them, see DetectedPayments.kt
const MethodChannel _channel =
    MethodChannel('com.kashew/notification_listener');

Future<List<Map<String, dynamic>>> getDetectedPayments() async {
  if (getPlatform(ignoreEmulation: true) != PlatformOS.isAndroid) return [];
  try {
    String? payments =
        await _channel.invokeMethod<String>('getDetectedPayments');
    return List<Map<String, dynamic>>.from(json.decode(payments ?? "[]"));
  } catch (e) {
    print("Could not read the detected payments: " + e.toString());
    return [];
  }
}

Future<void> removeDetectedPayment(String? id) async {
  if (id == null) return;
  await _channel.invokeMethod('removeDetectedPayment', {"id": id});
}

Future<void> clearDetectedPayments() async {
  await _channel.invokeMethod('clearDetectedPayments');
}
