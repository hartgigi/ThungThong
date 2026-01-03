import 'package:flutter/services.dart';

Future<void> platformPlayCustomerAlert() async {
  await SystemSound.play(SystemSoundType.alert);
}

Future<void> platformPrimeCustomerAlert() async {}

