import 'package:cloud_firestore/cloud_firestore.dart';

class Subscription {
  final String id;
  final String userId;
  final String planId;
  final String planName;
  final int amount;
  final DateTime startDate;
  final DateTime endDate;
  final String status; // 'active', 'expired', 'cancelled'
  final DateTime? lastPaymentDate;
  
  Subscription({
    required this.id,
    required this.userId,
    required this.planId,
    required this.planName,
    required this.amount,
    required this.startDate,
    required this.endDate,
    required this.status,
    this.lastPaymentDate,
  });
  
  bool get isActive => status == 'active' && endDate.isAfter(DateTime.now());
  bool get isExpired => endDate.isBefore(DateTime.now());
  bool get isCancelled => status == 'cancelled';
  int get daysRemaining => endDate.difference(DateTime.now()).inDays;
  int get daysActive => DateTime.now().difference(startDate).inDays;
  
  factory Subscription.fromMap(String id, Map<String, dynamic> data) {
    return Subscription(
      id: id,
      userId: data['userId']?.toString() ?? '',
      planId: data['planId']?.toString() ?? '',
      planName: data['planName']?.toString() ?? '',
      amount: (data['amount'] as num?)?.toInt() ?? 0,
      startDate: (data['startDate'] as Timestamp?)?.toDate() ?? DateTime.now(),
      endDate: (data['endDate'] as Timestamp?)?.toDate() ?? DateTime.now(),
      status: data['status']?.toString() ?? 'inactive',
      lastPaymentDate: (data['lastPaymentDate'] as Timestamp?)?.toDate(),
    );
  }
  
  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'planId': planId,
      'planName': planName,
      'amount': amount,
      'startDate': Timestamp.fromDate(startDate),
      'endDate': Timestamp.fromDate(endDate),
      'status': status,
      if (lastPaymentDate != null)
        'lastPaymentDate': Timestamp.fromDate(lastPaymentDate!),
    };
  }
  
  Subscription copyWith({
    String? id,
    String? userId,
    String? planId,
    String? planName,
    int? amount,
    DateTime? startDate,
    DateTime? endDate,
    String? status,
    DateTime? lastPaymentDate,
  }) {
    return Subscription(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      planId: planId ?? this.planId,
      planName: planName ?? this.planName,
      amount: amount ?? this.amount,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      status: status ?? this.status,
      lastPaymentDate: lastPaymentDate ?? this.lastPaymentDate,
    );
  }
}