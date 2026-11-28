import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';

import '../../core/formatters.dart';
import '../../features/armada/models/armada.dart';
import 'timeline.dart';

bool _tanggalLocaleReady = false;

void _ensureTanggalLocale() {
  if (_tanggalLocaleReady) return;
  initializeDateFormatting('id_ID');
  _tanggalLocaleReady = true;
}

/// Alur status ritase yang dibaca langsung dari [RitaseItem].
/// Hanya menampilkan informasi; tidak ada aksi yang bisa dipicu dari sini.
class RitaseStatusTimeline extends StatelessWidget {
  const RitaseStatusTimeline({super.key, required this.ritase});

  final RitaseItem ritase;

  bool get _dariProduksi =>
      ritase.sumberMuatan == 'produksi' || ritase.pengirimanId != null;

  @override
  Widget build(BuildContext context) {
    _ensureTanggalLocale();

    return Timeline(
      items: [
        TimelineItem(
          title: 'Muatan dicatat',
          timeLabel: fmtTanggal(ritase.tanggal),
          status: TimelineStatus.done,
        ),
        if (_dariProduksi)
          TimelineItem(
            title: 'Selesai diproduksi',
            timeLabel: fmtTanggalWaktu(ritase.selesaiProduksiPada),
            status: ritase.selesaiProduksiPada != null
                ? TimelineStatus.done
                : TimelineStatus.pending,
          ),
        TimelineItem(
          title: 'Timbang & Verifikasi Logistik',
          timeLabel: '-',
          status: ritase.isVerifiedLogistik
              ? TimelineStatus.done
              : ritase.isMenungguVerifikasi
              ? TimelineStatus.current
              : TimelineStatus.pending,
        ),
        TimelineItem(
          title: 'Verifikasi Security',
          timeLabel: '-',
          status: ritase.isVerifiedSecurity
              ? TimelineStatus.done
              : ritase.isVerifiedLogistik
              ? TimelineStatus.current
              : TimelineStatus.pending,
        ),
        TimelineItem(
          title: 'Selesai',
          timeLabel: fmtTanggalWaktu(ritase.selesaiPada),
          status: ritase.isSelesai
              ? TimelineStatus.done
              : TimelineStatus.pending,
        ),
      ],
    );
  }
}
