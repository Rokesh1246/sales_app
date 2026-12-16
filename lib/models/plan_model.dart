/// Subscription plan model for Free, 10-User Growth, and Unlimited AI plans.
class PlanModel {
  const PlanModel({
    required this.id,
    required this.name,
    required this.tagline,
    required this.monthlyPrice,
    required this.yearlyPrice,
    required this.userLimitLabel,
    required this.features,
    this.isHighlighted = false,
    this.badgeText,
  });

  final String id;
  final String name;
  final String tagline;
  final int monthlyPrice;
  final int yearlyPrice;
  final String userLimitLabel;
  final List<String> features;
  final bool isHighlighted;
  final String? badgeText;

  String priceLabel({required bool yearly}) {
    final amount = yearly ? yearlyPrice : monthlyPrice;
    if (amount == 0) return 'Free';
    return '₹$amount/${yearly ? 'yr' : 'mo'}';
  }
}

/// Recorded payment transaction entry displayed on the Payment screen.
class PaymentTransaction {
  const PaymentTransaction({
    required this.id,
    required this.planName,
    required this.amountLabel,
    required this.method,
    required this.paidAt,
    this.status = 'Success',
  });

  final String id;
  final String planName;
  final String amountLabel;
  final String method;
  final DateTime paidAt;
  final String status;
}
