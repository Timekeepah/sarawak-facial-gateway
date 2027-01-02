import 'dart:async';

import 'package:sfg_mobile/core/models/app_failure.dart';
import 'package:sfg_mobile/features/dashboard/data/dashboard_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

/// Live Supabase implementation of [DashboardRepository] matching `CONTRACT.md` section 5.
class SupabaseDashboardRepository implements DashboardRepository {
  SupabaseDashboardRepository({
    required this._client,
    this.topUpTimeout = const Duration(seconds: 15),
  });

  final SupabaseClient _client;
  final Duration topUpTimeout;
  final StreamController<DashboardSnapshot> _controller =
      StreamController<DashboardSnapshot>.broadcast();
  String? _pendingTopUpKey;
  double? _pendingTopUpAmount;
  String? _pendingTopUpUserId;
  bool _topUpInFlight = false;

  @override
  Stream<DashboardSnapshot> watchDashboard() => _controller.stream;

  @override
  Future<DashboardSnapshot> refresh() async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      throw const AppFailure('Sign in again to continue.', code: 'unauth');
    }

    final profileFuture = _client
        .from('profiles')
        .select('full_name')
        .eq('id', userId)
        .single();
    final walletRow = await _client
        .from('wallets')
        .select('id,balance,currency')
        .eq('user_id', userId)
        .isFilter('family_member_id', null)
        .single();
    final walletId = walletRow['id'] as String?;

    final results = await Future.wait<Object?>([
      profileFuture,
      walletId == null || walletId.isEmpty
          ? Future<List<Object?>>.value(const [])
          : _client
                .from('transactions')
                .select('id,type,status,amount,merchant_name,created_at')
                .eq('wallet_id', walletId)
                .isFilter('family_member_id', null)
                .order('created_at', ascending: false)
                .limit(5),
    ]);

    final profileRow = results[0]! as Map<String, Object?>;
    final txRows = (results[1]! as List<Object?>).cast<Map<String, Object?>>();

    final fullName = (profileRow['full_name'] as String? ?? 'Citizen').trim();
    final greetingName = fullName.split(' ').first;
    final balance = double.tryParse('${walletRow['balance']}') ?? 0;

    final activity = txRows
        .map((row) {
          final type = row['type'] as String? ?? 'purchase';
          final status = row['status'] as String? ?? 'completed';
          final isCredit =
              type == 'topup' || type == 'transfer_in' || type == 'reversal';
          final merchant = row['merchant_name'] as String?;
          return DashboardActivityItem(
            id: row['id'] as String,
            title: merchant != null && merchant.isNotEmpty
                ? merchant
                : _titleForType(type),
            amount: double.tryParse('${row['amount']}') ?? 0,
            isCredit: isCredit,
            status: status,
            occurredAt:
                DateTime.tryParse(row['created_at'] as String? ?? '') ??
                DateTime.now(),
          );
        })
        .toList(growable: false);

    final snapshot = DashboardSnapshot(
      userId: userId,
      greetingName: greetingName,
      wallet: WalletSummary(
        currency: walletRow['currency'] as String? ?? 'MYR',
        availableBalance: balance,
        familyMemberCount: 0,
      ),
      recentActivity: activity,
    );
    if (_client.auth.currentUser?.id == userId && !_controller.isClosed) {
      _controller.add(snapshot);
    }
    return snapshot;
  }

  void _clearPendingTopUp() {
    _pendingTopUpKey = null;
    _pendingTopUpAmount = null;
    _pendingTopUpUserId = null;
  }

  void _clearPendingTopUpIfMatches(String key) {
    if (_pendingTopUpKey == key) {
      _clearPendingTopUp();
    }
  }

  @override
  Future<void> simulateTopUp(double amount) async {
    if (amount < 1 || amount > 5000) {
      throw const AppFailure(
        'Enter an amount between MYR 1.00 and MYR 5,000.00.',
        code: 'invalid_amount',
      );
    }
    if (_topUpInFlight) {
      throw const AppFailure(
        'A top-up is already in progress. Please wait.',
        code: 'topup_in_progress',
      );
    }
    _topUpInFlight = true;
    final userId = _client.auth.currentUser?.id;
    final canReuse =
        _pendingTopUpKey != null &&
        _pendingTopUpAmount == amount &&
        _pendingTopUpUserId == userId;
    final key = canReuse ? _pendingTopUpKey! : const Uuid().v4();
    _pendingTopUpKey = key;
    _pendingTopUpAmount = amount;
    _pendingTopUpUserId = userId;

    var succeeded = false;
    try {
      await _client
          .rpc<void>(
            'sfg_user_topup_wallet',
            params: {'p_amount': amount, 'p_idempotency_key': key},
          )
          .timeout(topUpTimeout);
      _clearPendingTopUpIfMatches(key);
      succeeded = true;
    } on PostgrestException catch (error) {
      final statusCode = int.tryParse((error.code ?? '').trim());
      if (statusCode != null && statusCode >= 500 && statusCode < 600) {
        // Gateway/server 5xx does not prove the write failed; keep the key.
        throw const AppFailure(
          'Could not confirm whether the top-up completed. Try again safely.',
          code: 'topup_unknown_outcome',
        );
      }
      // Server explicitly refused the top-up; clear only if this call owns it.
      _clearPendingTopUpIfMatches(key);
      throw AppFailure(
        error.message.isNotEmpty ? error.message : 'Top-up failed.',
        code: error.code,
      );
    } catch (_) {
      // Outcome is unknown (timeout/lost response): keep the same idempotency key.
      throw const AppFailure(
        'Could not confirm whether the top-up completed. Try again safely.',
        code: 'topup_unknown_outcome',
      );
    } finally {
      _topUpInFlight = false;
    }

    if (succeeded) {
      try {
        await refresh();
      } catch (_) {
        // Top-up already succeeded; ignore transient refresh failure.
      }
    }
  }

  String _titleForType(String type) {
    return switch (type) {
      'topup' => 'Wallet Top-Up',
      'purchase' => 'Kiosk Payment',
      'transfer_in' => 'Transfer Received',
      'transfer_out' => 'Transfer Sent',
      'reversal' => 'Reversal',
      _ => 'Wallet Activity',
    };
  }

  @override
  void dispose() {
    _clearPendingTopUp();
    unawaited(_controller.close());
  }
}
