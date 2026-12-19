import '../../core/payment/payment_service.dart';
import '../../shared/models/payment_model.dart';

abstract class PaymentRepository implements PaymentService {
  Future<PaymentModel> recordManualPayment({
    required String memberId,
    required String busId,
    required String dateKey,
    required bool isPaid,
  });
}
