library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

class AppointmentConfirmation {
  const AppointmentConfirmation({required this.message, required this.nonce});

  final String message;

  final int nonce;
}

class AppointmentConfirmationController
    extends Notifier<AppointmentConfirmation?> {
  @override
  AppointmentConfirmation? build() => null;

  void show(String message) {
    state = AppointmentConfirmation(
      message: message,
      nonce: (state?.nonce ?? 0) + 1,
    );
  }

  void clear() => state = null;
}

final appointmentConfirmationProvider =
    NotifierProvider<
      AppointmentConfirmationController,
      AppointmentConfirmation?
    >(AppointmentConfirmationController.new);
