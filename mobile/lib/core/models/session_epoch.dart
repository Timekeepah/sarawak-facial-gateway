/// Monotonically increasing login/session counter shared across auth and
/// persistence layers so stale async jobs from an older login (including an
/// earlier login of the same person) can never write local data after sign-out.
class SessionEpoch {
  int _value = 0;

  /// Current session epoch.
  int get current => _value;

  /// Advances to the next epoch and returns it.
  int advance() => ++_value;
}
