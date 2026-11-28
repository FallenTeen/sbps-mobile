import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:sbps_mobile/core/api_client.dart';
import 'package:sbps_mobile/core/outbox/outbox_repository.dart';
import 'package:sbps_mobile/core/outbox/outbox_sync_service.dart';
import 'package:sbps_mobile/core/outbox/pending_action.dart';
import 'package:sbps_mobile/features/armada/armada_providers.dart';
import 'package:sbps_mobile/features/armada/armada_repository.dart';
import 'package:sbps_mobile/features/armada/models/armada.dart';
import 'package:sbps_mobile/features/armada/models/pengiriman_siap_muat.dart';
import 'package:sbps_mobile/features/armada/ritase_draft_store.dart';
import 'package:sbps_mobile/features/armada/ritase_input_screen.dart';
import 'package:sbps_mobile/features/armada/ritase_model.dart';
import 'package:sbps_mobile/features/version/version_gate.dart';
import 'package:sbps_mobile/shared/theme/app_theme.dart';

class _ConstantGate extends VersionGateController {
  @override
  Future<VersionGateState> build() async => VersionGateState.ok;
}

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

class _CapturingRepository extends ArmadaRepository {
  _CapturingRepository(this.outbox)
    : super(
        api: ApiClient(dio: Dio()),
        outbox: outbox,
        sync: OutboxSyncService(
          outbox,
          ApiClient(dio: Dio()),
          connectivityStream: () => const Stream.empty(),
        ),
      );

  final _CapturingOutbox outbox;
}

ArmadaSaya _armada({
  double? kapasitasNilai,
  String? kapasitasSatuan,
  String? kapasitas,
}) => ArmadaSaya(
  id: 'armada-1',
  platNomor: 'B 1234 ABC',
  jenis: 'truk',
  kapasitas: kapasitas,
  kapasitasNilai: kapasitasNilai,
  kapasitasSatuan: kapasitasSatuan,
);

/// Payload Task 3: nested `produk`/`mesin`, `hasil_output` & `satuan_output`.
PengirimanSiapMuat _pengiriman() => PengirimanSiapMuat.fromJson({
  'id': 'kirim-1',
  'waktu_muat': '2026-11-28T02:00:00',
  'tujuan_alamat': 'Lokasi Proyek A',
  'status': 'siap_muat',
  'produk': {'nama': 'Split 1-2', 'satuan_output': 'm3'},
  'mesin': {'nama': 'Excavator A', 'kode': 'EX-01'},
  'hasil_output': '8.5',
  'satuan_output': 'm3',
  'selesai_produksi_pada': '2026-11-28T10:00:00',
  'proyek': {'nama': 'Proyek A'},
  'titik': {'nama': 'Titik 1'},
});

Widget _app({
  required ArmadaSaya armada,
  required List<PengirimanSiapMuat> pengiriman,
  ArmadaRepository? repository,
  Future<List<PengirimanSiapMuat>>? pengirimanFuture,
  RitaseDraftSaver? saveRecords,
}) => ProviderScope(
  overrides: [
    if (repository != null)
      armadaRepositoryProvider.overrideWithValue(repository),
    armadaSayaProvider.overrideWith((ref) => Future.value([armada])),
    pengirimanSiapMuatProvider.overrideWith(
      (ref) => pengirimanFuture ?? Future.value(pengiriman),
    ),
    versionGateProvider.overrideWith(() => _ConstantGate()),
  ],
  child: MaterialApp(
    theme: AppTheme.lightTheme,
    home: RitaseInputScreen(
      saveRecords: saveRecords ?? RitaseDraftStore.saveRecords,
    ),
  ),
);

Future<void> _openForm(WidgetTester tester) async {
  await tester.tap(find.text('Baru'));
  await tester.pumpAndSettle();
}

Future<void> _pilihProduksi(WidgetTester tester) async {
  await tester.tap(find.text('Produksi'));
  await tester.pumpAndSettle();

  final item = find.text('Split 1-2');
  await tester.ensureVisible(item);
  await tester.tap(item);
  await tester.pumpAndSettle();
}

Finder _muatanJumlahField() =>
    find.widgetWithText(TextField, 'Jumlah Muatan');

Finder _simpanButton() => find.ancestor(
  of: find.text('Simpan Muatan #1'),
  matching: find.byWidgetPredicate((w) => w is FilledButton),
);

Finder _dropdownM3() => find.byWidgetPredicate(
  (w) => w is DropdownButtonFormField<String> && w.initialValue == 'm3',
);

PengirimanSiapMuat _pengirimanTanpaOutput() =>
    PengirimanSiapMuat.fromJson({
      'id': 'kirim-2',
      'waktu_muat': '2026-11-28T03:00:00',
      'tujuan_alamat': 'Lokasi Proyek B',
      'status': 'siap_muat',
      'produk': {'nama': 'Pasir 2-3', 'satuan_output': 'm3'},
      'mesin': {'nama': 'Excavator B'},
      'hasil_output': null,
      'satuan_output': 'm3',
      'selesai_produksi_pada': '2026-11-28T11:00:00',
    });

void main() {
  late Directory hiveDir;

  setUpAll(() async {
    hiveDir = await Directory.systemTemp.createTemp('ritase_sumber_muatan');
    Hive.init(hiveDir.path);
    await initializeDateFormatting('id_ID');
    Intl.defaultLocale = 'id_ID';
  });

  setUp(() async {
    await RitaseDraftStore.clear();
  });

  tearDownAll(() async {
    await Hive.close();
    if (hiveDir.existsSync()) hiveDir.deleteSync(recursive: true);
  });

  testWidgets(
    'memilih pengiriman mengisi jumlah/satuan muatan dan menampilkan selesai produksi',
    (tester) async {
      await tester.pumpWidget(
        _app(armada: _armada(), pengiriman: [_pengiriman()]),
      );
      await tester.pumpAndSettle();
      await _openForm(tester);
      await _pilihProduksi(tester);

      expect(
        tester.widget<TextField>(_muatanJumlahField()).controller?.text,
        '8.5',
      );
      expect(_dropdownM3(), findsOneWidget);
      expect(find.textContaining('Selesai produksi'), findsOneWidget);
      expect(find.text('Excavator A'), findsWidgets);
    },
  );

  testWidgets(
    'pindah ke pengiriman tanpa hasil_output mengosongkan angka muatan',
    (tester) async {
      await tester.pumpWidget(
        _app(
          armada: _armada(),
          pengiriman: [_pengiriman(), _pengirimanTanpaOutput()],
        ),
      );
      await tester.pumpAndSettle();
      await _openForm(tester);
      await _pilihProduksi(tester);

      expect(tester.widget<TextField>(_muatanJumlahField()).controller?.text, '8.5');

      final option = find.text('Pasir 2-3');
      await tester.ensureVisible(option);
      await tester.tap(option);
      await tester.pumpAndSettle();

      expect(tester.widget<TextField>(_muatanJumlahField()).controller?.text, '');
      expect(_dropdownM3(), findsOneWidget);
    },
  );

  testWidgets('field hasil auto-fill tetap bisa diedit', (tester) async {
    await tester.pumpWidget(
      _app(armada: _armada(), pengiriman: [_pengiriman()]),
    );
    await tester.pumpAndSettle();
    await _openForm(tester);
    await _pilihProduksi(tester);

    final field = _muatanJumlahField();
    await tester.ensureVisible(field);
    await tester.pumpAndSettle();

    final widget = tester.widget<TextField>(field);
    expect(widget.enabled, isNot(false));
    expect(widget.readOnly, isFalse);

    await tester.enterText(field, '9.25');
    await tester.pump();
    expect(tester.widget<TextField>(field).controller?.text, '9.25');
  });

  testWidgets(
    'muatan melebihi kapasitas menampilkan peringatan, Simpan tetap aktif',
    (tester) async {
      await tester.pumpWidget(
        _app(
          armada: _armada(
            kapasitasNilai: 8,
            kapasitasSatuan: 'm3',
            kapasitas: '8 m3',
          ),
          pengiriman: [_pengiriman()],
        ),
      );
      await tester.pumpAndSettle();
      await _openForm(tester);
      await _pilihProduksi(tester);

      expect(find.textContaining('8 m³'), findsOneWidget);
      expect(_simpanButton(), findsOneWidget);
      expect(
        tester.widget<FilledButton>(_simpanButton()).onPressed,
        isNotNull,
      );
    },
  );

  testWidgets('kapasitas legacy Excavator PC200 tidak memunculkan peringatan', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        armada: _armada(kapasitas: 'Excavator PC200'),
        pengiriman: [_pengiriman()],
      ),
    );
    await tester.pumpAndSettle();
    await _openForm(tester);
    await _pilihProduksi(tester);

    expect(find.textContaining('kapasitas'), findsNothing);
    expect(
      tester.widget<FilledButton>(_simpanButton()).onPressed,
      isNotNull,
    );
  });

  testWidgets('kapasitas ton vs muatan m3 tidak memunculkan peringatan', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        armada: _armada(kapasitasNilai: 8, kapasitasSatuan: 'ton'),
        pengiriman: [_pengiriman()],
      ),
    );
    await tester.pumpAndSettle();
    await _openForm(tester);
    await _pilihProduksi(tester);

    expect(find.textContaining('kapasitas'), findsNothing);
    expect(
      tester.widget<FilledButton>(_simpanButton()).onPressed,
      isNotNull,
    );
  });

  testWidgets('edit record berpindah di layout expanded tidak menimpa state', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.runAsync(() => RitaseDraftStore.saveRecords([
      RitaseRecord(
        id: 'record-1',
        index: 1,
        armadaId: 'armada-1',
        jumlah: 1,
        satuan: 'rit',
        createdAt: DateTime(2026, 11, 28, 8),
        muatanJumlah: 8.5,
        muatanSatuan: 'm3',
        sumberMuatan: 'produksi',
        pengirimanId: 'kirim-1',
      ),
      RitaseRecord(
        id: 'record-2',
        index: 2,
        armadaId: 'armada-1',
        jumlah: 2,
        satuan: 'rit',
        createdAt: DateTime(2026, 11, 28, 9),
        muatanJumlah: 4,
        muatanSatuan: 'm3',
        sumberMuatan: 'produksi',
        pengirimanId: 'kirim-2',
      ),
    ]));

    await tester.pumpWidget(
      _app(armada: _armada(), pengiriman: [_pengiriman()]),
    );
    await tester.pumpAndSettle();

    final edit = find.text('Edit');
    expect(edit, findsNWidgets(2));

    await tester.tap(edit.at(0));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('ritase-record-record-1')),
      findsOneWidget,
    );
    expect(
      tester.widget<TextField>(_muatanJumlahField()).controller?.text,
      '8.5',
    );

    await tester.tap(edit.at(1));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('ritase-record-record-2')),
      findsOneWidget,
    );
    expect(
      tester.widget<TextField>(_muatanJumlahField()).controller?.text,
      '4.0',
    );
  });

  testWidgets('produksi tanpa pengiriman ditolak saat Simpan', (tester) async {
    await tester.pumpWidget(
      _app(armada: _armada(), pengiriman: [_pengiriman()]),
    );
    await tester.pumpAndSettle();
    await _openForm(tester);
    await tester.enterText(find.widgetWithText(TextField, 'Jumlah'), '1');
    await tester.tap(find.text('Produksi'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(_simpanButton());
    await tester.tap(_simpanButton(), warnIfMissed: false);
    await tester.pumpAndSettle();

    expect(find.text('Pilih pengiriman siap muat dulu'), findsOneWidget);
    expect(find.text('Tambah Muatan #1'), findsOneWidget);
  });

  testWidgets('Kirim Semua Muatan mengirim linkage produksi', (tester) async {
    final outbox = _CapturingOutbox();
    await tester.runAsync(() => RitaseDraftStore.saveRecords([
      RitaseRecord(
        id: 'record-1',
        index: 1,
        armadaId: 'armada-1',
        jumlah: 1,
        satuan: 'rit',
        createdAt: DateTime(2026, 11, 28, 8),
        muatanJumlah: 8.5,
        muatanSatuan: 'm3',
        sumberMuatan: 'produksi',
        pengirimanId: 'kirim-1',
      ),
      RitaseRecord(
        id: 'record-2',
        index: 2,
        armadaId: 'armada-1',
        jumlah: 2,
        satuan: 'rit',
        createdAt: DateTime(2026, 11, 28, 9),
        muatanJumlah: 4,
        muatanSatuan: 'm3',
        sumberMuatan: 'produksi',
        pengirimanId: 'kirim-2',
      ),
    ]));

    await tester.pumpWidget(
      _app(
        armada: _armada(),
        pengiriman: [_pengiriman()],
        repository: _CapturingRepository(outbox),
        saveRecords: (_) async {},
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Kirim Semua Muatan'));
    await tester.pumpAndSettle();

    expect(outbox.enqueued, hasLength(2));
    for (final action in outbox.enqueued) {
      expect(action.payloadData['sumber_muatan'], 'produksi');
      expect(action.payloadData['pengiriman_id'], isNotEmpty);
      expect(action.payloadData['muatan_satuan'], 'm3');
    }
  });

  testWidgets('kartu pengiriman edit muncul setelah provider selesai', (
    tester,
  ) async {
    final completer = Completer<List<PengirimanSiapMuat>>();
    await tester.runAsync(() => RitaseDraftStore.saveRecords([
      RitaseRecord(
        id: 'record-1',
        index: 1,
        armadaId: 'armada-1',
        jumlah: 1,
        satuan: 'rit',
        createdAt: DateTime(2026, 11, 28, 8),
        muatanJumlah: 8.5,
        muatanSatuan: 'm3',
        sumberMuatan: 'produksi',
        pengirimanId: 'kirim-1',
      ),
    ]));

    await tester.pumpWidget(
      _app(
        armada: _armada(),
        pengiriman: const [],
        pengirimanFuture: completer.future,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.textContaining('Selesai produksi'), findsNothing);

    completer.complete([_pengiriman()]);
    await tester.pumpAndSettle();

    expect(find.textContaining('Selesai produksi'), findsOneWidget);
    expect(find.text('Excavator A'), findsWidgets);
  });
}