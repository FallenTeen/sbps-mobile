import '../../core/api_client.dart';
import 'models/pengiriman_siap_muat.dart';

/// Repository pengiriman siap muat (linkage produksi → ritase).
///
/// Read-only: endpoint GET tidak memakai outbox.
class PengirimanSiapMuatRepository {
  PengirimanSiapMuatRepository({required ApiClient api}) : _api = api;

  final ApiClient _api;

  /// GET /armada/pengiriman-siap-muat - daftar pengiriman selesai produksi.
  ///
  /// Endpoint membungkus item di `data.pengiriman`; `data.items` diterima
  /// sebagai fallback untuk kompatibilitas bentuk respons lain.
  Future<List<PengirimanSiapMuat>> getPengirimanSiapMuat() async {
    final res = await _api.get<List<PengirimanSiapMuat>>(
      '/armada/pengiriman-siap-muat',
      parse: (raw) {
        final map = raw is Map
            ? Map<String, dynamic>.from(raw)
            : const <String, dynamic>{};
        final list = map['pengiriman'] is List
            ? map['pengiriman']
            : map['items'];
        final parsed = <PengirimanSiapMuat>[];
        if (list is List) {
          for (final item in list) {
            if (item is Map) {
              final value =
                  PengirimanSiapMuat.fromJson(Map<String, dynamic>.from(item));
              if (value.id.trim().isNotEmpty) parsed.add(value);
            }
          }
        }
        return parsed;
      },
    );
    return res.data ?? const [];
  }
}