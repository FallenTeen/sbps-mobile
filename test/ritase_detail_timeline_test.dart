import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sbps_mobile/features/armada/models/armada.dart';
import 'package:sbps_mobile/shared/theme/app_theme.dart';
import 'package:sbps_mobile/shared/widgets/ritase_status_timeline.dart';

Map<String, dynamic> _payload({List<dynamic>? timeline}) => {
  'id': 'ritase-1',
  'tanggal': '2026-11-20',
  'jumlah_rit': 3,
  'status': 'disetujui',
  'armada_id': 'armada-1',
  'armada_plat': 'B 1234 ABC',
  'driver_nama': 'Driver Satu',
  'sumber_angka_resmi': 'driver',
  'satuan_volume': 'ritase',
  'timeline': ?timeline,
};

const Set<String> _stageLabels = {
  'Muatan dicatat',
  'Selesai diproduksi',
  'Timbang & Verifikasi Logistik',
  'Verifikasi Security',
  'Selesai',
};

Widget _timelineApp(RitaseItem item) => MaterialApp(
  theme: AppTheme.lightTheme,
  home: Scaffold(
    body: SingleChildScrollView(child: RitaseStatusTimeline(ritase: item)),
  ),
);

List<String> _renderedStages(WidgetTester tester) => tester
    .widgetList<Text>(find.byType(Text))
    .map((widget) => widget.data ?? '')
    .where(_stageLabels.contains)
    .toList();

void main() {
  testWidgets('timeline produksi menampilkan lima stage secara berurutan', (
    tester,
  ) async {
    final item = RitaseItem(
      id: 'ritase-produksi',
      tanggal: '2026-11-20',
      sumberMuatan: 'produksi',
      pengirimanId: 'pengiriman-9',
      selesaiProduksiPada: '2026-11-20T01:00:00.000Z',
    );

    await tester.pumpWidget(_timelineApp(item));

    expect(find.byType(RitaseStatusTimeline), findsOneWidget);
    expect(_renderedStages(tester), [
      'Muatan dicatat',
      'Selesai diproduksi',
      'Timbang & Verifikasi Logistik',
      'Verifikasi Security',
      'Selesai',
    ]);
  });

  testWidgets('timeline manual tidak menampilkan stage produksi', (
    tester,
  ) async {
    final item = RitaseItem(
      id: 'ritase-manual',
      tanggal: '2026-11-20',
      sumberMuatan: 'manual',
    );

    await tester.pumpWidget(_timelineApp(item));

    expect(_renderedStages(tester), [
      'Muatan dicatat',
      'Timbang & Verifikasi Logistik',
      'Verifikasi Security',
      'Selesai',
    ]);
    expect(find.text('Selesai diproduksi'), findsNothing);
  });

  testWidgets('timeline dengan timestamp kosong tidak melempar', (
    tester,
  ) async {
    await tester.pumpWidget(
      _timelineApp(
        const RitaseItem(
          id: 'ritase-kosong',
          tanggal: null,
          sumberMuatan: 'produksi',
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.byType(RitaseStatusTimeline), findsOneWidget);
    expect(find.text('-'), findsNWidgets(5));
  });

  test('detail dengan timeline terparse lengkap', () {
    final item = RitaseItem.fromJson(_payload(timeline: [
      {
        'key': 'diverifikasi_logistik',
        'label': 'Verifikasi logistik',
        'state': 'done',
        'badge': 'Terverifikasi',
        'at': '2026-11-20T02:15:00.000Z',
        'actor': 'Logistik Satu',
        'details': [
          {'label': 'Jumlah verifikasi', 'value': '15,5'},
        ],
      },
    ]));

    expect(item.timeline, hasLength(1));
    expect(item.timeline.first.key, 'diverifikasi_logistik');
    expect(item.timeline.first.state, 'done');
    expect(item.timeline.first.badge, 'Terverifikasi');
    expect(item.timeline.first.details.first.label, 'Jumlah verifikasi');
  });

  test('state skipped dan unknown jadi pending di model', () {
    final item = RitaseItem.fromJson(_payload(timeline: [
      {'key': 'a', 'label': 'A', 'state': 'skipped'},
      {'key': 'b', 'label': 'B', 'state': 'aneh'},
    ]));

    expect(item.timeline.map((e) => e.state).toList(), ['pending', 'pending']);
  });

  test('list tanpa timeline tetap aman', () {
    final item = RitaseItem.fromJson(_payload());
    expect(item.timeline, isEmpty);
  });
}
