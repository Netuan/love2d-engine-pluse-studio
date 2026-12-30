/// Daily token/request quota tracker per model with UTC daily rollover and warning threshold.
class ModelQuota {
  ModelQuota({
    required this.modelId,
    required this.dailyTokenLimit,
    this.usedTokens = 0,
    this.warningRatio = 0.8,
  });

  final String modelId;
  final int dailyTokenLimit;
  final double warningRatio;
  int usedTokens;

  double get ratio =>
      dailyTokenLimit <= 0 ? 1.0 : (usedTokens / dailyTokenLimit).clamp(0.0, 1.0);

  bool get isNearLimit => ratio >= warningRatio;
  int get remainingTokens => (dailyTokenLimit - usedTokens).clamp(0, dailyTokenLimit);

  void recordUsage(int tokens) {
    if (tokens > 0) usedTokens += tokens;
  }

  void reset() {
    usedTokens = 0;
  }
}

class QuotaTracker {
  QuotaTracker({DateTime Function()? clock})
      : _clock = clock ?? DateTime.now,
        _dayKey = _utcDayKey((clock ?? DateTime.now)());

  final DateTime Function() _clock;
  String _dayKey;
  final Map<String, ModelQuota> _models = {};

  static String _utcDayKey(DateTime dt) {
    final u = dt.toUtc();
    final m = u.month.toString().padLeft(2, '0');
    final d = u.day.toString().padLeft(2, '0');
    return '${u.year}-$m-$d';
  }

  void _rolloverIfNeeded() {
    final today = _utcDayKey(_clock());
    if (today == _dayKey) return;
    _dayKey = today;
    for (final quota in _models.values) {
      quota.reset();
    }
  }

  void register(ModelQuota quota) {
    _rolloverIfNeeded();
    _models[quota.modelId] = quota;
  }

  ModelQuota getOrRegister(String modelId, {int defaultDailyLimit = 100000}) {
    _rolloverIfNeeded();
    return _models.putIfAbsent(
      modelId,
      () => ModelQuota(modelId: modelId, dailyTokenLimit: defaultDailyLimit),
    );
  }

  void record(String modelId, int tokens, {int defaultDailyLimit = 100000}) {
    getOrRegister(modelId, defaultDailyLimit: defaultDailyLimit).recordUsage(tokens);
  }

  List<ModelQuota> get all {
    _rolloverIfNeeded();
    return _models.values.toList(growable: false);
  }
}
