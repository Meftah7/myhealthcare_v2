library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../services/ai/report_ai_client.dart';

class AssistantConnection extends AsyncNotifier<GatewayReadiness> {
  @override
  Future<GatewayReadiness> build() {
    final client = ref.watch(reportAiClientProvider);
    if (!client.isConfigured) {
      return Future.value(GatewayReadiness.unconfigured);
    }
    return client.checkReadiness();
  }

  Future<void> recheck() async {
    final client = ref.read(reportAiClientProvider);
    if (!client.isConfigured) {
      state = const AsyncData(GatewayReadiness.unconfigured);
      return;
    }
    state = const AsyncLoading();
    state = AsyncData(await client.checkReadiness());
  }

  void reportFailure(ReportAiFailureKind kind) {
    final next = switch (kind) {
      ReportAiFailureKind.network => GatewayReadiness.unreachable,
      ReportAiFailureKind.unauthorized => GatewayReadiness.unauthorized,
      ReportAiFailureKind.providerUnavailable =>
        GatewayReadiness.providerUnavailable,
      ReportAiFailureKind.unavailable => GatewayReadiness.unconfigured,
      _ => null,
    };
    if (next != null) state = AsyncData(next);
  }

  Future<GatewayReadiness> current() => future;
}

final assistantConnectionProvider =
    AsyncNotifierProvider<AssistantConnection, GatewayReadiness>(
      AssistantConnection.new,
    );

final assistantReadinessProvider = Provider<GatewayReadiness>((ref) {
  final async = ref.watch(assistantConnectionProvider);
  return async.isLoading
      ? GatewayReadiness.checking
      : async.valueOrNull ?? GatewayReadiness.unreachable;
});
