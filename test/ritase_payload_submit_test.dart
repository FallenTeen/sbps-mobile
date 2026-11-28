import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sbps_mobile/core/api_client.dart';
import 'package:sbps_mobile/core/outbox/outbox_repository.dart';
import 'package:sbps_mobile/core/outbox/outbox_sync_service.dart';
import 'package:sbps_mobile/core/outbox/pending_action.dart';
import 'package:sbps_mobile/features/armada/armada_repository.dart';

class _CapturingOutbox extends OutboxRepository {
  final List<PendingAction> enqueued = [];

  @override
  Future<OutboxSendResult> enqueue(
    PendingAction action,
    Future<OutboxSendResult> Function(PendingAction) send,
  ) async {
    enqueued.add(action);
    return OutboxSendResult.queued;
  }
}

ArmadaRepository _repo(_CapturingOutbox outbox) => ArmadaRepository(
      api: ApiClient(dio: Dio()),
      outbox: outbox,
      sync: OutboxSyncService(
        outbox,
        ApiClient(dio: Dio()),
        connectivityStream: () => const Stream.empty(),
      ),
    );

void main() {
  test('submitRitase mengirim linkage produksi ke payload outbox', () async {
    final outbox = _CapturingOutbox();

    await _repo(outbox).submitRitase(
      armadaId: 'armada-1',
      jumlahRit: 1,
      satuanVolume: 'ritase',
      muatanJenis: 'Split',
      muatanJumlah: 8.5,
      muatanSatuan: 'm3',
      sumberMuatan: 'produksi',
      pengirimanId: 'kirim-1',
    );

    final payload = outbox.enqueued.single.payloadData;
    expect(payload['sumber_muatan'], 'produksi');
    expect(payload['pengiriman_id'], 'kirim-1');
    expect(payload['muatan_satuan'], 'm3');
    expect(payload['jumlah_volume'], 8.5);
  });

  test('submitRitase tidak mengirim linkage kosong atau spasi', () async {
    final outbox = _CapturingOutbox();

    await _repo(outbox).submitRitase(
      armadaId: 'armada-1',
      jumlahRit: 1,
      satuanVolume: 'ritase',
      sumberMuatan: ' ',
      pengirimanId: '',
    );

    final payload = outbox.enqueued.single.payloadData;
    expect(payload.containsKey('sumber_muatan'), isFalse);
    expect(payload.containsKey('pengiriman_id'), isFalse);
  });

  test('submitRitase tidak mengirim muatan_satuan tanpa jumlah muatan', () async {
    final outbox = _CapturingOutbox();

    await _repo(outbox).submitRitase(
      armadaId: 'armada-1',
      jumlahRit: 3,
      satuanVolume: 'ritase',
      muatanSatuan: 'ton',
    );

    final payload = outbox.enqueued.single.payloadData;
    expect(payload.containsKey('jumlah_volume'), isFalse);
    expect(payload.containsKey('muatan_satuan'), isFalse);
  });
}
