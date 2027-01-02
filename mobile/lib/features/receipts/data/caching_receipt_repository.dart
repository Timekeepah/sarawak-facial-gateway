import 'package:sfg_mobile/core/models/session_epoch.dart';
import 'package:sfg_mobile/core/storage/sfg_local_db.dart';
import 'package:sfg_mobile/features/receipts/data/receipt_repository.dart';

/// Remote receipt loader wrapped by [CachingReceiptRepository].
abstract interface class ReceiptRemoteDataSource {
  Future<List<ReceiptRecord>> fetchReceiptsForUser(String userId);
}

/// SQLite-backed [ReceiptRepository] implementing `CONTRACT.md` F5.
///
/// Online loads replace the signed-in user's cached rows in `sfg_receipts.db`.
/// Offline / failed loads return only that user's saved rows with `isOffline = true`.
class CachingReceiptRepository implements ReceiptRepository {
  CachingReceiptRepository({
    required this._remoteDataSource,
    required this._localDb,
    required this._currentUserIdProvider,
    this._sessionEpoch,
  });

  final ReceiptRemoteDataSource _remoteDataSource;
  final SfgLocalDb _localDb;
  final String? Function() _currentUserIdProvider;
  final SessionEpoch? _sessionEpoch;
  int _requestSeq = 0;
  final Map<String, int> _latestSavedSeqByUser = <String, int>{};

  bool _isCurrent(String resolvedUserId, int? capturedEpoch, int dbEpoch) {
    if (_currentUserIdProvider() != resolvedUserId) {
      return false;
    }
    if (_localDb.writeEpochForUser(resolvedUserId) != dbEpoch) {
      return false;
    }
    final epoch = _sessionEpoch;
    return epoch == null || epoch.current == capturedEpoch;
  }

  @override
  Future<ReceiptLoadResult> loadReceipts({String? userId}) async {
    final resolvedUserId = userId ?? _currentUserIdProvider();
    if (resolvedUserId == null || resolvedUserId.isEmpty) {
      return const ReceiptLoadResult(receipts: [], isOffline: false);
    }
    final capturedEpoch = _sessionEpoch?.current;
    final dbEpoch = _localDb.writeEpochForUser(resolvedUserId);
    final requestSeq = ++_requestSeq;

    try {
      final remote = await _remoteDataSource.fetchReceiptsForUser(
        resolvedUserId,
      );
      if (!_isCurrent(resolvedUserId, capturedEpoch, dbEpoch)) {
        return const ReceiptLoadResult(receipts: [], isOffline: false);
      }
      if (requestSeq > (_latestSavedSeqByUser[resolvedUserId] ?? 0)) {
        await _localDb.replaceReceiptsForUser(
          resolvedUserId,
          remote.map((item) => item.toDbRow()).toList(growable: false),
          shouldWrite: () {
            if (!_isCurrent(resolvedUserId, capturedEpoch, dbEpoch)) {
              return false;
            }
            if (requestSeq <= (_latestSavedSeqByUser[resolvedUserId] ?? 0)) {
              return false;
            }
            _latestSavedSeqByUser[resolvedUserId] = requestSeq;
            return true;
          },
        );
      }
      if (!_isCurrent(resolvedUserId, capturedEpoch, dbEpoch)) {
        return const ReceiptLoadResult(receipts: [], isOffline: false);
      }
      return ReceiptLoadResult(
        receipts: remote
            .map(
              (item) => ReceiptRecord(
                id: item.id,
                userId: resolvedUserId,
                reference: item.reference,
                type: item.type,
                merchantName: item.merchantName,
                amountMyr: item.amountMyr,
                balanceAfter: item.balanceAfter,
                status: item.status,
                kioskId: item.kioskId,
                merchantLocation: item.merchantLocation,
                latitude: item.latitude,
                longitude: item.longitude,
                authMethod: item.authMethod,
                issuedAt: item.issuedAt,
                isCachedOffline: true,
              ),
            )
            .toList(growable: false),
        isOffline: false,
      );
    } catch (_) {
      if (!_isCurrent(resolvedUserId, capturedEpoch, dbEpoch)) {
        return const ReceiptLoadResult(receipts: [], isOffline: true);
      }
      final cachedRows = await _localDb.getReceiptsForUser(resolvedUserId);
      if (!_isCurrent(resolvedUserId, capturedEpoch, dbEpoch)) {
        return const ReceiptLoadResult(receipts: [], isOffline: true);
      }
      final cached = cachedRows
          .map(ReceiptRecord.fromDbRow)
          .toList(growable: false);
      return ReceiptLoadResult(receipts: cached, isOffline: true);
    }
  }

  @override
  Future<List<ReceiptRecord>> listReceipts({String? userId}) async {
    return (await loadReceipts(userId: userId)).receipts;
  }

  @override
  Future<ReceiptRecord?> getReceiptById(String id, {String? userId}) async {
    final resolvedUserId = userId ?? _currentUserIdProvider();
    if (resolvedUserId == null || resolvedUserId.isEmpty) {
      return null;
    }
    final cached = await _localDb.getReceiptByIdForUser(resolvedUserId, id);
    if (cached != null) {
      return ReceiptRecord.fromDbRow(cached);
    }
    final loaded = await loadReceipts(userId: resolvedUserId);
    for (final receipt in loaded.receipts) {
      if (receipt.id == id) {
        return receipt;
      }
    }
    return null;
  }

  @override
  Future<void> syncReceipts({String? userId}) async {
    await loadReceipts(userId: userId);
  }
}
