/// Daily token/request quota tracker per model with warning threshold.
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
}

class QuotaTracker {
  final Map<String, ModelQuota> _models = {};

  void register(ModelQuota quota) {
    _models[quota.modelId] = quota;
  }

  void record(String modelId, int tokens) {
    _models[modelId]?.recordUsage(tokens);
  }

  List<ModelQuota> get all => _models.values.toList(growable: false);
}
