import 'package:material_ui/material_ui.dart';

import '../models/plan_model.dart';

/// Supported payment methods shown on the Payment checkout screen.
enum PaymentMethodType {
  upi(label: 'UPI', subtitle: 'Google Pay, PhonePe, Paytm, BHIM'),
  card(label: 'Credit / Debit Card', subtitle: 'Visa, Mastercard, RuPay'),
  netBanking(label: 'Net Banking', subtitle: 'All major Indian & global banks'),
  bankTransfer(label: 'Bank Transfer / NEFT', subtitle: 'Invoice & corporate transfer');

  const PaymentMethodType({required this.label, required this.subtitle});

  final String label;
  final String subtitle;
}

/// Manages the 3 subscription plans, billing cycle, payment method, and transactions.
class BillingProvider extends ChangeNotifier {
  static const List<PlanModel> plans = [
    PlanModel(
      id: 'plan_free',
      name: 'Free Plan',
      tagline: 'Starter workspace for solo & small teams',
      monthlyPrice: 0,
      yearlyPrice: 0,
      userLimitLabel: 'Add up to 2 Persons',
      features: [
        'Add up to 2 persons (employees)',
        'Basic Lead capture & remarks',
        'Daily Follow-Up Calendar',
        'Standard Dashboard overview',
      ],
    ),
    PlanModel(
      id: 'plan_growth',
      name: 'Growth Plan',
      tagline: 'Scale your sales team & follow-ups',
      monthlyPrice: 999,
      yearlyPrice: 9990,
      userLimitLabel: 'Add up to 10 Persons',
      badgeText: 'Extra Team Tools',
      features: [
        'Add up to 10 persons (employees)',
        'Team Follow-Up History tracking',
        'Employee Territory Mapping',
        'CSV export & weekly lead analytics',
        'Priority email & chat support',
      ],
    ),
    PlanModel(
      id: 'plan_ai_ultimate',
      name: 'AI Ultimate Plan',
      tagline: 'Unlimited users powered by AI automation',
      monthlyPrice: 2499,
      yearlyPrice: 24990,
      userLimitLabel: 'Unlimited Persons',
      isHighlighted: true,
      badgeText: 'Best Value • AI',
      features: [
        'Unlimited persons (no seat cap)',
        'AI Visiting Card OCR Scanner',
        'AI Lead Scoring & Next Follow-up tips',
        'AI Weekly Sales Insights & summaries',
        'Custom Lead Settings & dedicated support',
      ],
    ),
  ];

  String _activePlanId = 'plan_free';
  String _selectedCheckoutPlanId = 'plan_ai_ultimate';
  bool _isYearly = false;
  PaymentMethodType _selectedMethod = PaymentMethodType.upi;
  bool _isProcessing = false;
  final List<PaymentTransaction> _transactions = [];

  String get activePlanId => _activePlanId;
  String get selectedCheckoutPlanId => _selectedCheckoutPlanId;
  bool get isYearly => _isYearly;
  PaymentMethodType get selectedMethod => _selectedMethod;
  bool get isProcessing => _isProcessing;
  List<PaymentTransaction> get transactions => List.unmodifiable(_transactions);

  PlanModel get activePlan => plans.firstWhere(
        (p) => p.id == _activePlanId,
        orElse: () => plans.first,
      );

  PlanModel get selectedCheckoutPlan => plans.firstWhere(
        (p) => p.id == _selectedCheckoutPlanId,
        orElse: () => plans.last,
      );

  void toggleBillingCycle(bool yearly) {
    if (_isYearly == yearly) return;
    _isYearly = yearly;
    notifyListeners();
  }

  void selectPlanForCheckout(String planId) {
    _selectedCheckoutPlanId = planId;
    notifyListeners();
  }

  void setPaymentMethod(PaymentMethodType method) {
    _selectedMethod = method;
    notifyListeners();
  }

  Future<PaymentTransaction> completePayment() async {
    _isProcessing = true;
    notifyListeners();
    try {
      final plan = selectedCheckoutPlan;
      _activePlanId = plan.id;
      final tx = PaymentTransaction(
        id: 'TXN-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}',
        planName: plan.name,
        amountLabel: plan.priceLabel(yearly: _isYearly),
        method: _selectedMethod.label,
        paidAt: DateTime.now(),
      );
      _transactions.insert(0, tx);
      return tx;
    } finally {
      _isProcessing = false;
      notifyListeners();
    }
  }
}
