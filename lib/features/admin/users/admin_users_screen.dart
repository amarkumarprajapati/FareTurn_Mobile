import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/utils/app_toast.dart';
import '../../../core/utils/date_utils.dart';
import '../../../shared/models/attendance_model.dart';
import '../../../shared/models/payment_model.dart';
import '../../../shared/models/user_model.dart';
import '../../authentication/providers/auth_provider.dart';

class AdminUsersScreen extends ConsumerStatefulWidget {
  const AdminUsersScreen({super.key});

  @override
  ConsumerState<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends ConsumerState<AdminUsersScreen> {
  DateTime _selectedDate = AppDateUtils.todayLocal();
  String _searchQuery = '';
  bool _loading = true;
  List<UserModel> _members = [];
  Map<String, AttendanceModel> _attendanceByMember = {};
  Map<String, PaymentModel> _paymentByMember = {};

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    try {
      final user = ref.read(authProvider).user;
      final busId = user?.busId ?? 'BUS-101';
      final dateKey = AppDateUtils.toApiDate(_selectedDate);

      final members = await ref.read(memberRepositoryProvider).getMembers();
      final attendance = await ref
          .read(attendanceRepositoryProvider)
          .getAttendanceByDate(date: dateKey, busId: '');
      final payments = await ref
          .read(paymentRepositoryProvider)
          .getPaymentHistory(date: _selectedDate);

      if (!mounted) return;
      setState(() {
        _members = members;
        _attendanceByMember = {for (final a in attendance) a.memberId: a};
        _paymentByMember = {for (final p in payments) p.memberId: p};
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      AppToast.showError(context, 'Failed to load users. Please retry.');
    }
  }

  Future<void> _toggleAttendance(UserModel member, bool value) async {
    try {
      final admin = ref.read(authProvider).user;
      final busId = admin?.busId ?? 'BUS-101';
      final dateKey = AppDateUtils.toApiDate(_selectedDate);
      final repo = ref.read(attendanceRepositoryProvider);

      final updated = value
          ? await repo.markPresent(
              memberId: member.id,
              busId: busId,
              date: dateKey,
              markedBy: admin?.id ?? 'ADM-001',
            )
          : await repo.markAbsent(
              memberId: member.id,
              busId: busId,
              date: dateKey,
              markedBy: admin?.id ?? 'ADM-001',
            );

      if (!mounted) return;
      setState(() => _attendanceByMember[member.id] = updated);
      AppToast.showSuccess(
        context,
        '${member.name} marked ${value ? "Present" : "Absent"}',
      );
    } catch (e) {
      if (!mounted) return;
      AppToast.showError(context, 'Could not update attendance');
    }
  }

  Future<void> _togglePayment(UserModel member, bool value) async {
    final admin = ref.read(authProvider).user;
    final busId = admin?.busId ?? 'BUS-101';
    final dateKey = AppDateUtils.toApiDate(_selectedDate);

    final updated = await ref.read(paymentRepositoryProvider).recordManualPayment(
          memberId: member.id,
          busId: busId,
          dateKey: dateKey,
          isPaid: value,
        );

    if (!mounted) return;
    setState(() => _paymentByMember[member.id] = updated);
    AppToast.showSuccess(
      context,
      'Payment ${value ? "recorded" : "set to pending"} for ${member.name}',
    );
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2024),
      lastDate: DateTime.now().add(const Duration(days: 30)),
    );
    if (picked != null) {
      _selectedDate = AppDateUtils.dateOnly(picked);
      await _loadData();
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _members.where((m) {
      if (_searchQuery.trim().isEmpty) return true;
      final q = _searchQuery.toLowerCase();
      return m.name.toLowerCase().contains(q) ||
          m.id.toLowerCase().contains(q) ||
          m.mobile.contains(q);
    }).toList();

    final presentCount = _members
        .where((m) => _attendanceByMember[m.id]?.isPresent ?? false)
        .length;
    final absentCount = _members.length - presentCount;
    final paidCount = _members
        .where((m) => _paymentByMember[m.id]?.isPaid ?? false)
        .length;
    final pendingPaymentCount = _members.length - paidCount;

    return Scaffold(
      appBar: AppBar(title: const Text('All Users')),
      body: Column(
        children: [
          // Date selector & Search
          Container(
            color: AppColors.surface,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Column(
              children: [
                Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.chevron_left_rounded),
                      onPressed: () {
                        _selectedDate =
                            _selectedDate.subtract(const Duration(days: 1));
                        _loadData();
                      },
                    ),
                    Expanded(
                      child: InkWell(
                        onTap: _pickDate,
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            vertical: 8,
                            horizontal: 12,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.background,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.calendar_today_rounded, size: 16),
                              const SizedBox(width: 8),
                              Text(
                                AppDateUtils.toDisplayDate(_selectedDate),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.chevron_right_rounded),
                      onPressed: () {
                        _selectedDate =
                            _selectedDate.add(const Duration(days: 1));
                        _loadData();
                      },
                    ),
                    TextButton(
                      onPressed: () {
                        _selectedDate = AppDateUtils.todayLocal();
                        _loadData();
                      },
                      child: const Text('Today'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  decoration: const InputDecoration(
                    hintText: 'Search by name, ID, or mobile...',
                    prefixIcon: Icon(Icons.search_rounded),
                    isDense: true,
                  ),
                  onChanged: (v) => setState(() => _searchQuery = v),
                ),
                const SizedBox(height: 12),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _SummaryPill(
                        label: 'Total: ${_members.length}',
                        color: AppColors.primary,
                      ),
                      _SummaryPill(
                        label: 'Present: $presentCount',
                        color: AppColors.success,
                      ),
                      _SummaryPill(
                        label: 'Absent: $absentCount',
                        color: AppColors.danger,
                      ),
                      _SummaryPill(
                        label: 'Paid: $paidCount',
                        color: AppColors.success,
                      ),
                      _SummaryPill(
                        label: 'Pending: $pendingPaymentCount',
                        color: AppColors.warning,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : filtered.isEmpty
                    ? const Center(child: Text('No matching members found.'))
                    : RefreshIndicator(
                        onRefresh: _loadData,
                        child: ListView.separated(
                          padding: const EdgeInsets.all(16),
                          itemCount: filtered.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final member = filtered[index];
                            final att = _attendanceByMember[member.id];
                            final pay = _paymentByMember[member.id];
                            final isPresent = att?.isPresent ?? false;
                            final isPaid = pay?.isPaid ?? false;

                            return Card(
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  children: [
                                    Row(
                                      children: [
                                        CircleAvatar(
                                          backgroundColor: AppColors.primary,
                                          child: Text(
                                            member.initials,
                                            style: const TextStyle(
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                member.name,
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w700,
                                                  fontSize: 15,
                                                ),
                                              ),
                                              Text(
                                                '${member.id} • ${member.mobile}',
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  color:
                                                      AppColors.textSecondary,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                    const Divider(height: 18),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: CheckboxListTile(
                                            dense: true,
                                            contentPadding: EdgeInsets.zero,
                                            controlAffinity:
                                                ListTileControlAffinity.leading,
                                            activeColor: AppColors.success,
                                            value: isPresent,
                                            onChanged: (val) =>
                                                _toggleAttendance(
                                              member,
                                              val ?? false,
                                            ),
                                            title: Text(
                                              isPresent ? 'Present' : 'Absent',
                                              style: TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w600,
                                                color: isPresent
                                                    ? AppColors.success
                                                    : AppColors.danger,
                                              ),
                                            ),
                                          ),
                                        ),
                                        Expanded(
                                          child: CheckboxListTile(
                                            dense: true,
                                            contentPadding: EdgeInsets.zero,
                                            controlAffinity:
                                                ListTileControlAffinity.leading,
                                            activeColor: AppColors.success,
                                            value: isPaid,
                                            onChanged: (val) => _togglePayment(
                                              member,
                                              val ?? false,
                                            ),
                                            title: Text(
                                              isPaid
                                                  ? 'Payment Done'
                                                  : 'Pending',
                                              style: TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w600,
                                                color: isPaid
                                                    ? AppColors.success
                                                    : AppColors.warning,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}

class _SummaryPill extends StatelessWidget {
  const _SummaryPill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(right: 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
