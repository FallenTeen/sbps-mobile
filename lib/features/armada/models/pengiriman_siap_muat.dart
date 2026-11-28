// Model pengiriman siap muat (linkage produksi) - payload Task 3.
///
/// Dipakai form input muatan untuk memilih pengiriman yang sudah selesai
/// produksi dan mengisi jumlah/satuan muatan otomatis. Bentuk payload:
/// `{ id, waktu_muat, tujuan_alamat, status, produk: {nama, satuan_output},
/// mesin: {nama, kode}, hasil_output, satuan_output, selesai_produksi_pada,
/// proyek, titik }`.
library;

import '../../../core/json_num.dart';

/// Normalisasi satuan output ke satuan tampilan UI:
/// `m3`/`m³` → `m3`, `tonase`/`ton` → `ton`, `kg` → `kg`,
/// `ritase`/`rit` → `rit`. Unknown/null → `ton` (fallback legacy).
String _normalizeSatuanTampilan(Object? raw) =>
    switch (raw?.toString().trim().toLowerCase()) {
      'm3' || 'm³' => 'm3',
      'tonase' || 'ton' => 'ton',
      'kg' => 'kg',
      'ritase' || 'rit' => 'rit',
      _ => 'ton',
    };

String? _namaDari(Object? raw) {
  if (raw is Map) return raw['nama']?.toString();
  return raw?.toString();
}

/// Produk hasil produksi pada satu pengiriman.
class PengirimanProduk {
  const PengirimanProduk({this.nama, this.satuanOutput});

  final String? nama;
  final String? satuanOutput;

  factory PengirimanProduk.fromJson(Map<String, dynamic> json) =>
      PengirimanProduk(
        nama: json['nama']?.toString(),
        satuanOutput: json['satuan_output']?.toString(),
      );
}

/// Mesin/unit produksi yang menghasilkan pengiriman.
class PengirimanMesin {
  const PengirimanMesin({this.nama, this.kode});

  final String? nama;
  final String? kode;

  factory PengirimanMesin.fromJson(Map<String, dynamic> json) =>
      PengirimanMesin(
        nama: json['nama']?.toString(),
        kode: json['kode']?.toString(),
      );
}

/// Satu pengiriman yang sudah selesai produksi dan siap dimuat driver.
class PengirimanSiapMuat {
  const PengirimanSiapMuat({
    required this.id,
    this.waktuMuat,
    this.tujuanAlamat,
    this.status,
    this.produk,
    this.mesin,
    this.hasilOutput,
    this.satuanOutput,
    this.satuanTampilan = 'ton',
    this.selesaiProduksiPada,
    this.proyek,
    this.titik,
  });

  final String id;
  final String? waktuMuat;
  final String? tujuanAlamat;
  final String? status;
  final PengirimanProduk? produk;
  final PengirimanMesin? mesin;
  final double? hasilOutput;

  /// Satuan mentah dari wire (`m3`, `tonase`, `kg`, `ritase`, ...).
  final String? satuanOutput;

  /// Satuan siap tampil di form: `m3`, `ton`, `kg`, atau `rit`.
  final String satuanTampilan;

  final String? selesaiProduksiPada;
  final String? proyek;
  final String? titik;

  bool get hasSelesaiProduksi =>
      selesaiProduksiPada != null && selesaiProduksiPada!.trim().isNotEmpty;

  factory PengirimanSiapMuat.fromJson(Map<String, dynamic> json) {
    final produkMap = json['produk'] is Map
        ? Map<String, dynamic>.from(json['produk'] as Map)
        : null;
    final mesinMap = json['mesin'] is Map
        ? Map<String, dynamic>.from(json['mesin'] as Map)
        : null;
    final rawSatuan = json['satuan_output'] ?? produkMap?['satuan_output'];

    return PengirimanSiapMuat(
      id: json['id']?.toString() ?? '',
      waktuMuat: json['waktu_muat']?.toString(),
      tujuanAlamat: json['tujuan_alamat']?.toString(),
      status: json['status']?.toString(),
      produk: produkMap == null ? null : PengirimanProduk.fromJson(produkMap),
      mesin: mesinMap == null ? null : PengirimanMesin.fromJson(mesinMap),
      hasilOutput: parseNum(json['hasil_output']),
      satuanOutput: rawSatuan?.toString(),
      satuanTampilan: _normalizeSatuanTampilan(rawSatuan),
      selesaiProduksiPada: json['selesai_produksi_pada']?.toString(),
      proyek: _namaDari(json['proyek']),
      titik: _namaDari(json['titik']),
    );
  }
}