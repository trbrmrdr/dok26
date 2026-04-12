import '../models/forms.dart';
import '../models/ward.dart';

class ServerRuntimeState {
  const ServerRuntimeState({
    required this.ready,
    required this.statusLine,
    required this.lastBootLabel,
  });

  final bool ready;
  final String statusLine;
  final String lastBootLabel;
}

class ServerSyncResult {
  const ServerSyncResult({
    required this.statusLine,
    required this.syncedAtLabel,
  });

  final String statusLine;
  final String syncedAtLabel;
}

class ServerService {
  Future<ServerRuntimeState> boot() async {
    await Future<void>.delayed(const Duration(milliseconds: 220));
    return const ServerRuntimeState(
      ready: true,
      statusLine: 'Server listener поднят, очереди готовы.',
      lastBootLabel: 'сейчас',
    );
  }

  Future<ServerSyncResult> syncWard({
    required Ward ward,
    required DeviceBinding? binding,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 240));
    final source = binding?.adapterLabel ?? 'demo connector';
    return ServerSyncResult(
      statusLine: 'Server принял snapshot от $source.',
      syncedAtLabel: 'сейчас',
    );
  }

  Future<ServerSyncResult> sendSos({
    required Ward ward,
    required DeviceBinding? binding,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    return const ServerSyncResult(
      statusLine: 'Тревожный пакет отправлен на сервер и доверенным лицам.',
      syncedAtLabel: 'только что',
    );
  }
}
