import '../../app/constants/app_config.dart';
import '../../core/network/api_client.dart';
import '../../core/payment/upi_intent_service.dart';
import '../../core/utils/date_utils.dart';
import '../../shared/models/payment_model.dart';
import '../repositories/payment_repository.dart';

/// Handles direct UPI intent payments (`sagar8692090524-1@okhdfcbank`)
/// locally on the frontend without calling backend payment APIs.
class RemotePaymentService implements PaymentRepository {
  RemotePaymentService({
    required ApiClient apiClient,
    required UpiIntentService upiIntentService,
  }) : _upiIntentService = upiIntentService;

  final UpiIntentService _upiIntentService;
  final List<PaymentModel> _localPayments = [];

  @override
  Future<UpiPaymentRequest> createUpiPaymentRequest({
    required String memberId,
    required String busId,
    required double amount,
  }) async {
    final reqId = 'BC${DateTime.now().millisecondsSinceEpoch}';
    final todayKey = AppDateUtils.toApiDate(AppDateUtils.todayLocal());
    _localPayments.insert(
      0,
      PaymentModel(
        id: reqId,
        memberId: memberId,
        busId: busId,
        amount: amount,
        status: PaymentStatus.pending,
        transactionId: reqId,
        paymentDate: DateTime.now(),
        verificationStatus: PaymentVerificationStatus.unverified,
        dateKey: todayKey,
      ),
    );
    return UpiPaymentRequest(
      paymentId: reqId,
      transactionRef: reqId,
      upiId: AppConfig.receivingUpiId,
      payeeName: AppConfig.receivingUpiName,
      amount: amount,
      note: AppConfig.paymentNote,
    );
  }

  @override
  Future<bool> launchUpiPayment(UpiPaymentRequest request) {
    return _upiIntentService.launchUpiIntent(
      upiId: request.upiId,
      payeeName: request.payeeName,
      transactionRef: request.transactionRef,
      amount: request.amount,
      note: request.note,
    );
  }

  @override
  Future<PaymentModel> verifyPayment({
    required String paymentId,
    required String transactionRef,
  }) async {
    final idx = _localPayments.indexWhere((p) => p.id == paymentId);
    if (idx != -1) {
      return _localPayments[idx];
    }
    return PaymentModel(
      id: paymentId,
      memberId: '',
      busId: '',
      amount: AppConfig.busFeeAmountInr,
      status: PaymentStatus.pending,
      transactionId: transactionRef,
      paymentDate: DateTime.now(),
      verificationStatus: PaymentVerificationStatus.unverified,
      dateKey: AppDateUtils.toApiDate(AppDateUtils.todayLocal()),
    );
  }

  @override
  Future<List<PaymentModel>> getPaymentHistory({
    String? memberId,
    DateTime? date,
  }) async {
    final dateKey = date != null ? AppDateUtils.toApiDate(date) : null;
    return _localPayments.where((p) {
      if (memberId != null && p.memberId != memberId) return false;
      if (dateKey != null && p.dateKey != dateKey) return false;
      return true;
    }).toList();
  }

  @override
  Future<PaymentSummaryModel> getPaymentSummary({
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    final success =
        _localPayments.where((p) => p.status == PaymentStatus.success);
    final pending =
        _localPayments.where((p) => p.status == PaymentStatus.pending);
    final failed =
        _localPayments.where((p) => p.status == PaymentStatus.failed);

    return PaymentSummaryModel(
      todayCollection: success.fold(0.0, (s, p) => s + p.amount),
      successfulCount: success.length,
      pendingCount: pending.length,
      failedCount: failed.length,
    );
  }

  @override
  Future<PaymentModel> recordManualPayment({
    required String memberId,
    required String busId,
    required String dateKey,
    required bool isPaid,
  }) async {
    final id = 'PAY-$dateKey-$memberId';
    final record = PaymentModel(
      id: id,
      memberId: memberId,
      busId: busId,
      amount: AppConfig.busFeeAmountInr,
      status: isPaid ? PaymentStatus.success : PaymentStatus.pending,
      transactionId: 'MANUAL-${DateTime.now().millisecondsSinceEpoch}',
      paymentDate: DateTime.now(),
      verificationStatus: isPaid
          ? PaymentVerificationStatus.manualAdmin
          : PaymentVerificationStatus.unverified,
      dateKey: dateKey,
    );
    _localPayments.removeWhere((p) => p.id == id);
    _localPayments.insert(0, record);
    return record;
  }
}
