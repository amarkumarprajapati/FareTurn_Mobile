import '../../shared/models/payment_model.dart';

/// Abstract payment service so the actual backend payment verification API
/// can be plugged in without changing UI.
abstract class PaymentService {
  Future<UpiPaymentRequest> createUpiPaymentRequest({
    required String memberId,
    required String busId,
    required double amount,
  });

  Future<bool> launchUpiPayment(UpiPaymentRequest request);

  Future<PaymentModel> verifyPayment({
    required String paymentId,
    required String transactionRef,
  });

  Future<List<PaymentModel>> getPaymentHistory({
    String? memberId,
    DateTime? date,
  });

  Future<PaymentSummaryModel> getPaymentSummary({
    DateTime? startDate,
    DateTime? endDate,
  });
}
