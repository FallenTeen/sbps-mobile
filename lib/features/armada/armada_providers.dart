import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';
import '../auth/auth_providers.dart';
import '../presensi/presensi_providers.dart';
import 'armada_repository.dart';
import 'checklist_draft_store.dart';
import 'models/armada.dart';
import 'models/helper.dart';
import 'models/pengiriman_siap_muat.dart';
import 'pengiriman_siap_muat_repository.dart';

final armadaRepositoryProvider = Provider<ArmadaRepository>(
  (ref) => ArmadaRepository(
    api: ref.watch(apiClientProvider),
    outbox: ref.watch(outboxRepositoryProvider),
    sync: ref.watch(outboxSyncServiceProvider),
  ),
);

// ---------------------------------------------------------------------------
// Armada saya (kendaraan driver)
// ---------------------------------------------------------------------------

final armadaSayaProvider = FutureProvider.autoDispose<List<ArmadaSaya>>((ref) {
  return ref.watch(armadaRepositoryProvider).getArmadaSaya();
});

// ---------------------------------------------------------------------------
// Pengiriman siap muat (linkage produksi -> input ritase)
// ---------------------------------------------------------------------------

final pengirimanSiapMuatRepositoryProvider =
    Provider<PengirimanSiapMuatRepository>(
      (ref) => PengirimanSiapMuatRepository(api: ref.watch(apiClientProvider)),
    );

final pengirimanSiapMuatProvider =
    FutureProvider.autoDispose<List<PengirimanSiapMuat>>((ref) {
      return ref
          .watch(pengirimanSiapMuatRepositoryProvider)
          .getPengirimanSiapMuat();
    });

// ---------------------------------------------------------------------------
// Checklist harian armada
// ---------------------------------------------------------------------------

final checklistHariIniProvider =
    FutureProvider.autoDispose<List<ArmadaChecklist>>((ref) {
      return ref.watch(armadaRepositoryProvider).getChecklistHariIni();
    });

final checklistAkhirDoneProvider = FutureProvider.autoDispose
    .family<bool, String>((ref, armadaId) {
      return ChecklistDraftStore.isAkhirSubmitted(armadaId);
    });

// ---------------------------------------------------------------------------
// ODO awal proyek (1 baris per armada x proyek)
// ---------------------------------------------------------------------------

final odoAwalProyekProvider = FutureProvider.autoDispose
    .family<List<OdoAwalProyekItem>, String>((ref, armadaId) {
      return ref
          .watch(armadaRepositoryProvider)
          .getOdoAwalProyek(armadaId: armadaId);
    });

// ---------------------------------------------------------------------------
// Riwayat ritase (pagination)
// ---------------------------------------------------------------------------

class RitaseRiwayatState {
  const RitaseRiwayatState({
    this.items = const [],
    this.currentPage = 0,
    this.lastPage = 1,
    this.total = 0,
    this.loading = false,
    this.error,
  });

  final List<RitaseItem> items;
  final int currentPage;
  final int lastPage;
  final int total;
  final bool loading;
  final String? error;

  bool get hasMore => currentPage < lastPage;

  RitaseRiwayatState copyWith({
    List<RitaseItem>? items,
    int? currentPage,
    int? lastPage,
    int? total,
    bool? loading,
    String? error,
  }) => RitaseRiwayatState(
    items: items ?? this.items,
    currentPage: currentPage ?? this.currentPage,
    lastPage: lastPage ?? this.lastPage,
    total: total ?? this.total,
    loading: loading ?? this.loading,
    error: error,
  );
}

class RitaseRiwayatController extends Notifier<RitaseRiwayatState> {
  @override
  RitaseRiwayatState build() {
    Future.microtask(() => _loadPage(page: 1));
    return const RitaseRiwayatState(loading: true);
  }

  Future<void> _loadPage({required int page}) async {
    try {
      final result = await ref
          .read(armadaRepositoryProvider)
          .getRitase(page: page);
      state = state.copyWith(
        items: page == 1 ? result.items : [...state.items, ...result.items],
        currentPage: result.currentPage,
        lastPage: result.lastPage,
        total: result.total,
        loading: false,
      );
    } on ApiException catch (e) {
      state = state.copyWith(loading: false, error: e.message);
    } catch (_) {
      state = state.copyWith(
        loading: false,
        error: 'Gagal memuat riwayat ritase.',
      );
    }
  }

  Future<void> refresh() => _loadPage(page: 1);

  Future<void> selesaikan(String id) async {
    try {
      await ref.read(armadaRepositoryProvider).selesaikanRitase(id);
      await refresh();
      ref.invalidate(ritaseHariIniProvider);
    } on ApiException catch (e) {
      state = state.copyWith(error: e.message);
    }
  }

  Future<void> loadMore() async {
    if (state.loading || !state.hasMore) return;
    state = state.copyWith(loading: true);
    await _loadPage(page: state.currentPage + 1);
  }
}

final ritaseRiwayatProvider =
    NotifierProvider<RitaseRiwayatController, RitaseRiwayatState>(
      RitaseRiwayatController.new,
    );

final detailRitaseProvider = FutureProvider.autoDispose
    .family<RitaseItem, String>((ref, id) {
  return ref.watch(armadaRepositoryProvider).getRitaseDetail(id);
});

final ritaseHariIniProvider = FutureProvider.autoDispose
    .family<RitasePage, String>((ref, tanggal) {
  return ref.watch(armadaRepositoryProvider).getRitase(tanggal: tanggal);
});

// ---------------------------------------------------------------------------
// Helpers armada (Section 21 - PIC absenkan helper)
// ---------------------------------------------------------------------------

final helpersProvider = FutureProvider.autoDispose<List<Helper>>((ref) {
  return ref.watch(armadaRepositoryProvider).getHelpers();
});
