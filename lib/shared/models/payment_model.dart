enum PaymentStatus { success, pending, failed }

enum PaymentVerificationStatus { verified, manualAdmin, unverified }

class PaymentModel {
  const PaymentModel({
    required this.id,
    required this.memberId,
    required this.busId,
    required this.amount,
    required this.status,
    required this.transactionId,
    required this.paymentDate,
    required this.verificationStatus,
    this.memberName,
    this.dateKey,
  });

  final String id;
  final String memberId;
  final String busId;
  final double amount;
  final PaymentStatus status;
  final String transactionId;
  final DateTime paymentDate;
  final PaymentVerificationStatus verificationStatus;
  final String? memberName;
  final String? dateKey; // YYYY-MM-DD

  bool get isPaid => status == PaymentStatus.success;

  factory PaymentModel.fromJson(Map<String, dynamic> json) {
    final statusStr = (json['status'] as String? ?? 'pending').toLowerCase();
    final verStr = (json['verificationStatus'] as String? ?? statusStr)
        .toLowerCase();
    final paise = json['amountPaise'] as num?;
    final amountInr = paise != null
        ? paise.toDouble() / 100.0
        : ((json['amount'] as num?)?.toDouble() ?? 20);

    return PaymentModel(
      id: (json['paymentId'] ?? json['id'] ?? '').toString(),
      memberId: (json['memberId'] ?? '').toString(),
      busId: (json['busId'] ?? '').toString(),
      amount: amountInr,
      status: switch (statusStr) {
        'success' || 'verified' => PaymentStatus.success,
        'failed' => PaymentStatus.failed,
        _ => PaymentStatus.pending,
      },
      transactionId: (json['reference'] ?? json['transactionId'] ?? '')
          .toString(),
      paymentDate:
          DateTime.tryParse(
            (json['verifiedAt'] ?? json['paymentDate'] ?? json['date'] ?? '')
                .toString(),
          ) ??
          DateTime.now(),
      verificationStatus: switch (verStr) {
        'verified' => PaymentVerificationStatus.verified,
        'manualadmin' ||
        'manual_admin' => PaymentVerificationStatus.manualAdmin,
        _ => PaymentVerificationStatus.unverified,
      },
      memberName: json['memberName'] as String?,
      dateKey: (json['date'] ?? json['dateKey'])?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'memberId': memberId,
    'busId': busId,
    'amount': amount,
    'status': status.name,
    'transactionId': transactionId,
    'paymentDate': paymentDate.toIso8601String(),
    'verificationStatus': verificationStatus.name,
    'memberName': memberName,
    'dateKey': dateKey,
  };
}

class UpiPaymentRequest {
  const UpiPaymentRequest({
    required this.paymentId,
    required this.transactionRef,
    required this.upiId,
    required this.payeeName,
    required this.amount,
    required this.note,
  });

  final String paymentId;
  final String transactionRef;
  final String upiId;
  final String payeeName;
  final double amount;
  final String note;

  factory UpiPaymentRequest.fromJson(Map<String, dynamic> json) =>
      UpiPaymentRequest(
        paymentId: json['paymentId'] as String? ?? '',
        transactionRef: json['transactionRef'] as String? ?? '',
        upiId: json['upiId'] as String? ?? '',
        payeeName: json['payeeName'] as String? ?? '',
        amount: (json['amount'] as num?)?.toDouble() ?? 20,
        note: json['note'] as String? ?? 'Bus Fee',
      );
}

class PaymentSummaryModel {
  const PaymentSummaryModel({
    required this.todayCollection,
    required this.successfulCount,
    required this.pendingCount,
    required this.failedCount,
  });

  final double todayCollection;
  final int successfulCount;
  final int pendingCount;
  final int failedCount;

  factory PaymentSummaryModel.fromJson(Map<String, dynamic> json) {
    final paise = json['verifiedAmountPaise'] as num?;
    final total = paise != null
        ? paise.toDouble() / 100.0
        : ((json['todayCollection'] as num?)?.toDouble() ?? 0.0);
    return PaymentSummaryModel(
      todayCollection: total,
      successfulCount:
          (json['verified'] ?? json['successfulCount']) as int? ?? 0,
      pendingCount: (json['pending'] ?? json['pendingCount']) as int? ?? 0,
      failedCount: json['failedCount'] as int? ?? 0,
    );
  }
}
