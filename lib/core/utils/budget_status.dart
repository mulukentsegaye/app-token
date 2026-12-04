enum BudgetHealthStatus {
  healthy,
  warning,
  depleted;

  static BudgetHealthStatus fromRatio(double ratio) {
    if (ratio >= 1.0) return BudgetHealthStatus.depleted;
    if (ratio >= 0.75) return BudgetHealthStatus.warning;
    return BudgetHealthStatus.healthy;
  }
}
