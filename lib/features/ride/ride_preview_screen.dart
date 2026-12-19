import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../core/utils/validators.dart';
import 'data/connect_api.dart';
import 'ride_loading.dart';
import 'support_screen.dart';
import 'weekly_payments.dart';

const _navy = Color(0xFFF8FAFC);
const _cobalt = Color(0xFFF5B700);
const _skyAccent = Color(0xFFFFD042);
const _cardSurface = Color(0xFF0E1525);
const _darkBg = Color(0xFF070B14);
const _darkInk = Color(0xFF0A0F1A);
const _borderColor = Color(0xFF22304D);
const _mutedText = Color(0xFF94A3B8);
const _fare = 20;

enum _Payment { pending, checkout, reported, paid }

_Payment? _paymentStatus(Object? value) => switch (value) {
  'pending' => _Payment.pending,
  'checkout' => _Payment.checkout,
  'reported' => _Payment.reported,
  'confirmed' => _Payment.paid,
  _ => null,
};

List<Json> _rows(Json data, String key) =>
    (data[key] as List? ?? const []).cast<Json>();

class _Ride {
  _Ride(this.data);
  final Json data;
  String? get id => data['id'] as String?;
  String get date => data['date'] as String;
  String? get payer => (data['payer'] as Json?)?['name'] as String?;
  String? get payerUpiId => (data['payer'] as Json?)?['upiId'] as String?;
  String? get upiUrl => data['upiUrl'] as String?;
  bool get checkedIn => data['checkedIn'] == true;
  _Payment? get payment => _paymentStatus(data['paymentStatus']);
  Json? get totals => data['totals'] as Json?;
  bool get isPayer => totals != null;
  int get expected => (totals?['reimbursementDuePaise'] as int? ?? 0) ~/ 100;
  int get collected => (totals?['collectedPaise'] as int? ?? 0) ~/ 100;
  int get totalFare => (totals?['totalFarePaise'] as int? ?? 0) ~/ 100;
  List<Json> get roster => _rows(data, 'roster');
  Json? member(String id) {
    for (final rider in roster) {
      if (rider['id'] == id) return rider;
    }
    return null;
  }

  Map<String, _Payment> get riders => {
    for (final member in roster)
      member['id'] as String:
          _paymentStatus(member['paymentStatus']) ?? _Payment.pending,
  };
}

class RidePreviewScreen extends StatefulWidget {
  const RidePreviewScreen({super.key, required this.api});

  final ConnectApi api;

  @override
  State<RidePreviewScreen> createState() => _RidePreviewScreenState();
}

class _RidePreviewScreenState extends State<RidePreviewScreen>
    with WidgetsBindingObserver {
  ConnectApi get _api => widget.api;
  final _rides = <String, _Ride>{};
  List<Json> _groups = [];
  Json? _group;
  List<Json> _members = [];
  List<Json> _alerts = [];
  int _unread = 0;
  String? _alertCursor;
  String? _firstInboxCursor;
  int _firstInboxCount = 0;
  String? _historyCursor;
  String? _historyTo;
  bool _inboxLoading = false;
  _Ride? _todayRide;
  Timer? _poll;
  String? _loadError;
  int _tab = 0;
  DateTime? _historyDate;
  bool _loading = true;
  bool _busy = false;
  final _fetchingTabs = <int>{};
  int _historyRequest = 0;
  String get _rider => _api.profile?['id'] as String? ?? '';
  String get _profileName => _api.profile?['name'] as String? ?? 'Account';
  String? get _profilePhone => _api.profile?['phone'] as String?;
  String? get _groupName => _group?['name'] as String?;
  bool get _isGroupOwner => _group?['role'] == 'owner';
  String get _groupPath =>
      '/groups/${Uri.encodeComponent(_group!['id'] as String)}';
  _Ride get _ride => _todayRide!;
  String get _today => _ride.date;
  bool get _isPayer => _todayRide?.isPayer ?? false;
  List<Json> get _myAlerts => _alerts;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_restore());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _poll?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startPolling();
      unawaited(_pollInbox());
    } else {
      _poll?.cancel();
      if (state == AppLifecycleState.hidden ||
          state == AppLifecycleState.paused) {
        _releaseInactivePages();
      }
    }
  }

  bool get _foreground =>
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;

  void _releaseInactivePages() {
    if (_tab != 2) {
      _rides.clear();
      _historyCursor = null;
    }
    if (_tab != 4) _members = [];
    if (_tab != 3 &&
        _firstInboxCount > 0 &&
        _alerts.length > _firstInboxCount) {
      _alerts = _alerts.sublist(0, _firstInboxCount);
      _alertCursor = _firstInboxCursor;
    }
  }

  @override
  void didHaveMemoryPressure() {
    _releaseInactivePages();
  }

  void _startPolling() {
    _poll?.cancel();
    if (!_foreground) return;
    _poll = Timer.periodic(const Duration(seconds: 20), (_) => _pollInbox());
  }

  Future<void> _pollInbox() async {
    if (_foreground &&
        !_loading &&
        !_busy &&
        !_inboxLoading &&
        _api.profile != null) {
      try {
        await _loadInbox();
        if (mounted &&
            _foreground &&
            !_busy &&
            _todayRide != null &&
            (_tab == 0 || _tab == 1)) {
          await _loadToday();
        }
      } catch (_) {
        // Preserve the last successful inbox until the next poll or manual refresh.
      }
    }
  }

  void _message(String message) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));

  Future<void> _restore() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final response = await _api.get('/groups');
      if (!mounted) return;
      _groups = _rows(response, 'groups');
      final selected = _groups
          .where((group) => group['id'] == _group?['id'])
          .firstOrNull;
      if (selected != null || _groups.isNotEmpty) {
        await _selectGroup(selected ?? _groups.first);
      }
      if (mounted && _foreground) unawaited(_initialInbox());
    } catch (error) {
      if (mounted) setState(() => _loadError = error.toString());
    } finally {
      if (mounted) {
        setState(() => _loading = false);
        _startPolling();
      }
    }
  }

  Future<void> _initialInbox() async {
    try {
      await _loadInbox();
    } catch (error) {
      if (mounted && _foreground) _message(error.toString());
    }
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy || _loading) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (error) {
      if (!mounted) return;
      _message(error.toString());
      if (error is ConnectError && error.status == 409 && _group != null) {
        try {
          await _loadToday();
        } catch (_) {
          // Keep the conflict message visible.
        }
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _selectGroup(Json group) async {
    if (!mounted) return;
    setState(() {
      _group = group;
      _todayRide = null;
      _historyDate = null;
      _historyCursor = null;
      _rides.clear();
      _members = [];
      _tab = 0;
    });
    final path = _groupPath;
    final [details, today] = await Future.wait<Json>([
      _api.get(path),
      _api.get('$path/rides/today'),
    ]);
    if (!mounted) return;
    setState(() {
      _group = details;
      _todayRide = _Ride(today);
      _loadError = null;
    });
  }

  Future<void> _loadToday() async {
    final previous = _todayRide;
    final groupId = _group?['id'];
    final data = await _api.get('$_groupPath/rides/today');
    if (mounted &&
        groupId == _group?['id'] &&
        identical(previous, _todayRide)) {
      setState(() => _todayRide = _Ride(data));
    }
  }

  Future<void> _loadMembers() async {
    if (!_isGroupOwner) return;
    final path = _groupPath;
    final data = await _api.get('$path/members');
    if (mounted && _group != null && path == _groupPath) {
      setState(() => _members = _rows(data, 'members'));
    }
  }

  Future<void> _loadInbox({bool more = false}) async {
    if (_inboxLoading || (more && _alertCursor == null)) return;
    _inboxLoading = true;
    try {
      final data = await _api.get(
        '/notifications',
        query: {if (more) 'cursor': _alertCursor},
      );
      if (!mounted) return;
      setState(() {
        final loaded = _rows(data, 'notifications');
        if (more) {
          final known = _alerts.map((alert) => alert['id']).toSet();
          _alerts = [
            ..._alerts,
            ...loaded.where((alert) => known.add(alert['id'])),
          ];
          _alertCursor = data['nextCursor'] as String?;
        } else {
          _firstInboxCount = loaded.length;
          _firstInboxCursor = data['nextCursor'] as String?;
          final incoming = loaded.map((alert) => alert['id']).toSet();
          final older = _alerts
              .where((alert) => !incoming.contains(alert['id']))
              .toList();
          _alerts = [...loaded, ...older];
          if (older.isEmpty) _alertCursor = data['nextCursor'] as String?;
        }
        _unread = data['unreadCount'] as int;
      });
    } finally {
      _inboxLoading = false;
    }
  }

  Future<void> _loadHistory({bool more = false}) async {
    if (more && _historyCursor == null) return;
    final group = _group?['id'];
    final request = ++_historyRequest;
    final date = _historyDate;
    final selected = date == null
        ? null
        : DateFormat('yyyy-MM-dd').format(date);
    final to = more ? _historyTo! : selected ?? _today;
    final data = await _api.get(
      '$_groupPath/rides',
      query: {
        'from': selected ?? '1900-01-01',
        'to': to,
        if (more) 'cursor': _historyCursor,
      },
    );
    if (!mounted ||
        group != _group?['id'] ||
        request != _historyRequest ||
        date != _historyDate) {
      return;
    }
    setState(() {
      if (!more) _rides.clear();
      for (final row in _rows(data, 'rides')) {
        final ride = _Ride(row);
        if (ride.checkedIn || ride.isPayer) _rides[ride.date] = ride;
      }
      _historyCursor = data['nextCursor'] as String?;
      _historyTo = to;
    });
  }

  Future<void> _mutateRide(String method, String path, {Json? data}) async {
    final updated = await _api.request(method, path, data: data);
    if (mounted) setState(() => _todayRide = _Ride(updated));
  }

  void _claim() {
    if (_ride.payer != null) return;
    _run(() => _mutateRide('POST', '$_groupPath/rides/$_today/payer/claim'));
  }

  void _checkIn(bool checked) {
    if (_isPayer ||
        _ride.payment == _Payment.reported ||
        _ride.payment == _Payment.paid)
      return;
    _run(
      () => _mutateRide(
        'PUT',
        '$_groupPath/rides/$_today/attendance/me',
        data: {'checkedIn': checked},
      ),
    );
  }

  Future<void> _setPayerUpiId() async {
    final ride = _ride;
    if (!_isPayer) return;
    final form = GlobalKey<FormState>();
    var address = ride.payerUpiId ?? '';
    final selected = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Your receiving UPI ID'),
        content: Form(
          key: form,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: TextFormField(
            initialValue: address,
            autocorrect: false,
            decoration: const InputDecoration(
              labelText: 'UPI ID',
              hintText: 'name@bank',
              helperText: 'Riders will send ₹20 to this address.',
            ),
            onChanged: (value) => address = value,
            validator: Validators.upiId,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) {
                Navigator.pop(context, address.trim());
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (!mounted || selected == null || !_isPayer || _ride != ride) return;
    await _run(
      () => _mutateRide(
        'PUT',
        '/rides/${Uri.encodeComponent(ride.id!)}/payer/upi',
        data: {'upiId': selected},
      ),
    );
  }

  Future<void> _openWeeklyPayments() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) =>
            WeeklyPayments(api: _api, groupPath: _groupPath, today: _today),
      ),
    );
    if (!mounted) return;
    await _run(() async {
      await _loadToday();
      if (_tab == 2) await _loadHistory();
    });
  }

  Future<void> _openTab(int tab) async {
    if (_busy || _loading) return;
    setState(() => _tab = tab);
    await _refreshTab(tab);
  }

  Future<void> _refreshTab(int tab) async {
    if (_busy || _loading || !_fetchingTabs.add(tab)) return;
    final group = _group?['id'];
    setState(() {});
    try {
      switch (tab) {
        case 0 || 1:
          await _loadToday();
        case 2:
          await _loadHistory();
        case 3:
          await _loadInbox();
        case 4:
          await _loadMembers();
      }
    } catch (error) {
      if (mounted && _tab == tab && group == _group?['id']) {
        _message(error.toString());
      }
    } finally {
      if (mounted) {
        setState(() => _fetchingTabs.remove(tab));
        if (_tab == tab && _group != null && group != _group?['id']) {
          unawaited(_refreshTab(tab));
        }
      }
    }
  }

  Widget _drawer() => Drawer(
    backgroundColor: _cardSurface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.horizontal(right: Radius.circular(24)),
    ),
    child: Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(20, 48, 20, 20),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF1B1910), Color(0xFF0E1525)],
            ),
            border: Border(bottom: BorderSide(color: _borderColor)),
            borderRadius: BorderRadius.only(bottomRight: Radius.circular(24)),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: _cobalt, width: 2),
                ),
                child: const CircleAvatar(
                  radius: 26,
                  backgroundColor: Color(0xFF221E0E),
                  foregroundColor: _skyAccent,
                  child: Icon(Icons.person_outline_rounded, size: 28),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _profileName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _profilePhone ?? '',
                      style: const TextStyle(
                        color: _mutedText,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            children: [
              if (_groups.isNotEmpty) ...[
                const Padding(
                  padding: EdgeInsets.fromLTRB(12, 4, 12, 6),
                  child: Text(
                    'GROUPS',
                    style: TextStyle(
                      color: Color(0xFF5D7292),
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
                for (final group in _groups)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: ListTile(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      tileColor: group['id'] == _group?['id']
                          ? const Color(0xFF1F1C10)
                          : null,
                      leading: Icon(
                        group['id'] == _group?['id']
                            ? Icons.check_circle
                            : Icons.group_outlined,
                        color: group['id'] == _group?['id']
                            ? _cobalt
                            : _navy,
                      ),
                      title: Text(
                        group['name'] as String,
                        style: TextStyle(
                          fontWeight: group['id'] == _group?['id']
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: _navy,
                        ),
                      ),
                      onTap: () {
                        Navigator.pop(context);
                        _run(() => _selectGroup(group));
                      },
                    ),
                  ),
              ],
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                leading: const Icon(Icons.add_circle_outline, color: _navy),
                title: const Text('Create group'),
                onTap: () {
                  Navigator.pop(context);
                  _createGroup();
                },
              ),
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                leading: const Icon(Icons.login_outlined, color: _navy),
                title: const Text('Join group'),
                onTap: () {
                  Navigator.pop(context);
                  _joinGroup();
                },
              ),
              const Divider(height: 24),
              const Padding(
                padding: EdgeInsets.fromLTRB(12, 0, 12, 6),
                child: Text(
                  'ACCOUNT',
                  style: TextStyle(
                    color: _mutedText,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                leading: const Icon(Icons.person_outline, color: _navy),
                title: const Text('Update profile'),
                onTap: () {
                  Navigator.pop(context);
                  _editProfileDialog();
                },
              ),
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                leading: const Icon(Icons.settings_outlined, color: _navy),
                title: const Text('App settings'),
                onTap: () {
                  Navigator.pop(context);
                  _showAppSettings();
                },
              ),
              ListTile(
                leading: const Icon(Icons.help_outline, color: _navy),
                title: const Text('Help & feedback'),
                onTap: () {
                  Navigator.pop(context);
                  SupportScreen.show(context, _api);
                },
              ),
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                leading: const Icon(Icons.group_outlined, color: _navy),
                title: const Text('Group'),
                onTap: () {
                  Navigator.pop(context);
                  _openTab(4);
                },
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
          child: ListTile(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            leading: const Icon(Icons.logout, color: Color(0xFFBA303B)),
            title: const Text(
              'Sign out',
              style: TextStyle(
                color: Color(0xFFBA303B),
                fontWeight: FontWeight.w700,
              ),
            ),
            onTap: () {
              Navigator.pop(context);
              _run(_api.logout);
            },
          ),
        ),
      ],
    ),
  );

  Future<void> _editProfileDialog() async {
    final controller = TextEditingController(text: _profileName);
    final updated = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Update profile'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircleAvatar(
              radius: 32,
              backgroundColor: Color(0xFF221E0E),
              foregroundColor: _skyAccent,
              child: Icon(Icons.person_outline_rounded, size: 32),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              decoration: const InputDecoration(labelText: 'Display name'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (updated != null && updated.isNotEmpty && mounted) {
      setState(() {
        _api.profile = {...?_api.profile, 'name': updated};
      });
      _message('Profile updated.');
    }
  }

  void _showAppSettings() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('App settings'),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Daily bus fare: ₹$_fare'),
            SizedBox(height: 8),
            Text('Group: FareTurn'),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final unread = _unread;
    final activeTab = _groupName == null
        ? 4
        : (!_isPayer && _tab == 1 ? 0 : _tab);
    final readingTab = _fetchingTabs.contains(activeTab);
    final openingGroup =
        _loading || (_busy && _group != null && _todayRide == null);
    return Scaffold(
      backgroundColor: _darkBg,
      drawer: _drawer(),
      appBar: AppBar(
        backgroundColor: _darkBg,
        foregroundColor: _navy,
        title: Row(
          children: [
            const CircleAvatar(
              radius: 17,
              backgroundColor: Color(0xFF231F10),
              foregroundColor: _skyAccent,
              child: Icon(Icons.person_outline, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _profileName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (_profilePhone case final String phone)
                    Text(
                      phone,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        color: Color(0xFFD4E4FA),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
      body: openingGroup
          ? Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: const Padding(
                  padding: EdgeInsets.all(16),
                  child: RideLoading(label: 'Loading your rides…'),
                ),
              ),
            )
          : _loadError != null || (_group != null && _todayRide == null)
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_loadError ?? 'Unable to load the ride.'),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: _restore,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            )
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: AnimatedSwitcher(
                  duration: _motion,
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, animation) => FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position: Tween(
                        begin: const Offset(0, 0.025),
                        end: Offset.zero,
                      ).animate(animation),
                      child: child,
                    ),
                  ),
                  child: RefreshIndicator(
                    key: ValueKey((_group?['id'], activeTab)),
                    onRefresh: () =>
                        _group == null ? _restore() : _refreshTab(activeTab),
                    child: ListView(
                      key: PageStorageKey((_group?['id'], activeTab)),
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(16),
                      children: [
                        if (readingTab &&
                            ((activeTab == 2 && _rides.isEmpty) ||
                                (activeTab == 3 && _alerts.isEmpty)))
                          RideLoading(
                            label: activeTab == 2
                                ? 'Loading ride history…'
                                : 'Loading notifications…',
                          )
                        else ...[
                          if (_busy && !MediaQuery.disableAnimationsOf(context))
                            const LinearProgressIndicator(),
                          ...switch (activeTab) {
                            0 => _todayCards(),
                            1 => _payerCards(),
                            2 => _history(),
                            3 => _notifications(),
                            _ => _groupCards(),
                          },
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
      bottomNavigationBar: _groupName == null
          ? null
          : Builder(
              builder: (context) {
                final tabIds = [0, if (_isPayer) 1, 2, 3, 4];
                final effectiveTab = !_isPayer && _tab == 1 ? 0 : _tab;
                final selectedIndex = tabIds
                    .indexOf(effectiveTab)
                    .clamp(0, tabIds.length - 1);
                return NavigationBar(
                  selectedIndex: selectedIndex,
                  onDestinationSelected: _busy
                      ? null
                      : (index) => _openTab(tabIds[index]),
                  destinations: [
                    const NavigationDestination(
                      icon: Icon(Icons.directions_bus_outlined),
                      label: 'Today',
                    ),
                    if (_isPayer)
                      const NavigationDestination(
                        icon: Icon(Icons.payments_outlined),
                        label: 'Payer',
                      ),
                    const NavigationDestination(
                      icon: Icon(Icons.calendar_month_outlined),
                      label: 'History',
                    ),
                    NavigationDestination(
                      icon: Badge(
                        isLabelVisible: unread > 0,
                        label: Text('$unread'),
                        child: const Icon(Icons.notifications_outlined),
                      ),
                      label: 'Alerts',
                    ),
                    const NavigationDestination(
                      icon: Icon(Icons.group_outlined),
                      label: 'Group',
                    ),
                  ],
                );
              },
            ),
    );
  }

  Future<String?> _groupInput({
    required String title,
    required String label,
    required String action,
    required String? Function(String) validate,
  }) {
    final form = GlobalKey<FormState>();
    var value = '';
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Form(
          key: form,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: TextFormField(
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(labelText: label),
            onChanged: (text) => value = text,
            validator: (_) => validate(value.trim()),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate())
                Navigator.pop(context, value.trim());
            },
            child: Text(action),
          ),
        ],
      ),
    );
  }

  Future<void> _createGroup() async {
    final name = await _groupInput(
      title: 'Create your bus group',
      label: 'Group name',
      action: 'Create group',
      validate: (name) => Validators.displayName(name, label: 'Group name'),
    );
    if (!mounted || name == null) return;
    await _run(() async {
      final created = await _api.request(
        'POST',
        '/groups',
        data: {'name': name},
      );
      if (!mounted) return;
      setState(() => _groups = [..._groups, created]);
      await _selectGroup(created);
      if (mounted) await _openGroupMembers();
    });
  }

  Future<void> _joinGroup() async {
    final code = await _groupInput(
      title: 'Join a bus group',
      label: 'Invitation code',
      action: 'Join group',
      validate: (code) =>
          Validators.requiredField(code, label: 'Invitation code'),
    );
    if (!mounted || code == null) return;
    await _run(() async {
      final joined = await _api.request(
        'POST',
        '/groups/join',
        data: {'code': code},
      );
      if (!mounted) return;
      setState(
        () => _groups = [
          ..._groups.where((group) => group['id'] != joined['id']),
          joined,
        ],
      );
      await _selectGroup(joined);
    });
  }

  Future<void> _openGroupMembers() async {
    setState(() => _tab = 4);
    await _loadMembers();
  }

  Future<void> _inviteRider() async {
    if (!_isGroupOwner) return;
    await _run(() async {
      final invitation = await _api.request('POST', '$_groupPath/invitations');
      if (!mounted) return;
      final code = invitation['code'] as String;
      final expiry = DateTime.tryParse(invitation['expiresAt'] as String? ?? '')
          ?.toLocal();
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Invite a rider'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Share this single-use code with your friend.'),
              const SizedBox(height: 8),
              SelectableText(code),
              if (expiry != null)
                Text('Expires ${DateFormat('MMM d, h:mm a').format(expiry)}'),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Done'),
            ),
            FilledButton(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: code));
                if (context.mounted) Navigator.pop(context);
                if (mounted) _message('Invitation code copied.');
              },
              child: const Text('Copy code'),
            ),
          ],
        ),
      );
    });
  }

  Future<void> _exitGroup() async {
    final id = _group?['id'] as String?;
    final name = _groupName;
    if (id == null || name == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Exit $name?'),
        content: const Text(
          'You will no longer see today’s ride or payments for this group.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFBA303B),
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Exit group'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _run(() async {
      await _api.request('POST', '/groups/${Uri.encodeComponent(id)}/leave');
      await _restore();
    });
  }

  List<Widget> _groupCards() {
    final name = _groupName;
    if (name == null) {
      return [
        _heading('Set up your bus group'),
        _card(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Create a group or join with an invitation code.'),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _busy ? null : _createGroup,
                child: const Text('Create group'),
              ),
              OutlinedButton(
                onPressed: _busy ? null : _joinGroup,
                child: const Text('Join group'),
              ),
            ],
          ),
        ),
      ];
    }
    return [
      Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF1E1B0F), Color(0xFF0E1525)],
          ),
          border: Border.all(color: const Color(0xFF3F3515)),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(
                Icons.directions_bus_rounded,
                color: Colors.white,
                size: 26,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: _isGroupOwner
                          ? _cobalt
                          : Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      _isGroupOwner ? 'Group Owner' : 'Member',
                      style: TextStyle(
                        color: _isGroupOwner ? _darkInk : Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      _card(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Group details',
              style: TextStyle(
                color: _navy,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 14),
            _detailRow(Icons.badge_outlined, 'Group name', name),
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(Icons.tag, size: 18, color: _navy),
                const SizedBox(width: 10),
                const Text(
                  'Group ID: ',
                  style: TextStyle(color: _mutedText),
                ),
                Expanded(
                  child: SelectableText(
                    '${_group?['id'] ?? ''}',
                    style: const TextStyle(
                      color: _navy,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Copy Group ID',
                  icon: const Icon(Icons.copy_rounded, size: 18, color: _navy),
                  onPressed: () {
                    final id = '${_group?['id'] ?? ''}';
                    if (id.isEmpty) return;
                    Clipboard.setData(ClipboardData(text: id));
                    _message('Group ID copied.');
                  },
                ),
              ],
            ),
            const SizedBox(height: 6),
            _detailRow(
              Icons.schedule_outlined,
              'Time zone',
              '${_group?['timeZone'] ?? ''}',
            ),
            if (_isGroupOwner) ...[
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _busy ? null : _inviteRider,
                  icon: const Icon(Icons.person_add_outlined),
                  label: const Text('Invite rider'),
                ),
              ),
            ] else ...[
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFFBA303B),
                    side: const BorderSide(color: Color(0xFFBA303B)),
                  ),
                  onPressed: _busy ? null : _exitGroup,
                  icon: const Icon(Icons.exit_to_app),
                  label: const Text('Exit group'),
                ),
              ),
            ],
          ],
        ),
      ),
      if (_isGroupOwner) ...[
        _heading('Group members'),
        for (final member in _members)
          _card(
            Text(
              '${member['name']}${member['role'] == 'owner' ? ' · Owner' : ''}',
            ),
          ),
      ],
    ];
  }

  String _memberName(_Ride ride, String id) => id == _rider
      ? _profileName
      : ride.member(id)?['name'] as String? ?? 'Rider';

  Widget _card(Widget child, {Color? color}) => Card(
    color: color,
    margin: const EdgeInsets.only(bottom: 12),
    child: Padding(padding: const EdgeInsets.all(16), child: child),
  );

  Widget _heading(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 19,
        fontWeight: FontWeight.w800,
        color: _navy,
      ),
    ),
  );

  Widget _payerBanner() {
    final payer = _ride.payer;
    return _card(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            DateFormat('EEEE, MMM d').format(DateTime.parse(_today)),
            style: const TextStyle(color: _skyAccent, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 10),
          Text(
            payer == null
                ? 'Who’s paying today?'
                : _isPayer
                ? 'You’re paying for everyone'
                : '$payer is paying for everyone',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _isPayer
                ? '₹${_ride.collected} collected of ₹${_ride.expected}'
                : payer == null
                ? 'One person covers the ride. Each other rider owes ₹20.'
                : 'Pay $payer ₹20 after checking in.',
            style: const TextStyle(color: _mutedText),
          ),
          if (_isPayer) ...[
            const SizedBox(height: 14),
            LinearProgressIndicator(
              value: _ride.expected == 0 ? 0 : _ride.collected / _ride.expected,
              color: _cobalt,
              backgroundColor: const Color(0xFF282E3F),
              borderRadius: BorderRadius.circular(10),
            ),
          ],
        ],
      ),
      color: const Color(0xFF141824),
    );
  }

  List<Widget> _todayCards() {
    final status = _ride.payment;
    return [
      _payerBanner(),
      if (_isPayer) _attendanceCard(),
      _card(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _heading('Your ride status'),
            if (_ride.checkedIn)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF102A1E),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFF1D4B34)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.check_circle, color: Color(0xFF4ADE80)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _isPayer
                            ? 'Checked in · You’re the payer'
                            : 'Checked in for today',
                        style: const TextStyle(
                          color: Color(0xFF4ADE80),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              )
            else
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: _cobalt,
                  foregroundColor: _darkInk,
                ),
                onPressed: _busy ? null : () => _checkIn(true),
                icon: const Icon(Icons.directions_bus_outlined),
                label: const Text('Mark I’m riding'),
              ),
            const SizedBox(height: 8),
            if (_ride.payer == null)
              OutlinedButton.icon(
                onPressed: _busy ? null : _claim,
                icon: const Icon(Icons.payments_outlined),
                label: const Text('I’m paying today'),
              )
            else if (!_isPayer &&
                (status == _Payment.pending || status == _Payment.checkout))
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: _cobalt,
                  foregroundColor: _darkInk,
                ),
                onPressed: _busy ? null : _openWeeklyPayments,
                icon: const Icon(Icons.check_circle_outline),
                label: const Text('Pay for the week'),
              )
            else if (!_isPayer && status != null)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: status == _Payment.paid
                      ? const Color(0xFF102A1E)
                      : const Color(0xFF231F10),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: status == _Payment.paid
                        ? const Color(0xFF1D4B34)
                        : const Color(0xFF4A3F15),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      status == _Payment.paid
                          ? Icons.check_circle
                          : Icons.schedule,
                      color: status == _Payment.paid
                          ? const Color(0xFF4ADE80)
                          : _skyAccent,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _statusLabel(status),
                        style: TextStyle(
                          color: status == _Payment.paid
                              ? const Color(0xFF4ADE80)
                              : _skyAccent,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            if (_ride.checkedIn &&
                !_isPayer &&
                (status == null || status == _Payment.pending))
              TextButton(
                onPressed: _busy ? null : () => _checkIn(false),
                child: const Text('Undo check-in'),
              ),
          ],
        ),
      ),
      if (_isPayer) _rideTotals(),
      if (!_isPayer)
        _card(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Ride details',
                style: TextStyle(
                  color: _navy,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _detailTile(
                      Icons.group_outlined,
                      'Group',
                      _groupName ?? 'FareTurn',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _detailTile(
                      Icons.person_outline,
                      'Today’s payer',
                      _ride.payer ?? 'Not assigned',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _detailTile(
                      Icons.currency_rupee,
                      'Daily fare',
                      '₹$_fare / rider',
                    ),
                  ),
                  if (_ride.payerUpiId != null &&
                      _ride.payerUpiId!.isNotEmpty) ...[
                    const SizedBox(width: 10),
                    Expanded(
                      child: _detailTile(
                        Icons.account_balance_wallet_outlined,
                        'Payer UPI',
                        _ride.payerUpiId!,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
    ];
  }

  Widget _detailTile(IconData icon, String label, String value) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: const Color(0xFF131C30),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: _borderColor),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 16, color: _skyAccent),
            const SizedBox(width: 6),
            Text(
              label,
              style: const TextStyle(
                color: _mutedText,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: _navy,
            fontSize: 15,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    ),
  );

  Widget _detailRow(IconData icon, String label, String value) => Row(
    children: [
      Icon(icon, size: 18, color: _skyAccent),
      const SizedBox(width: 10),
      Text('$label: ', style: const TextStyle(color: _mutedText)),
      Expanded(
        child: Text(
          value,
          style: const TextStyle(color: _navy, fontWeight: FontWeight.w700),
          overflow: TextOverflow.ellipsis,
        ),
      ),
    ],
  );

  Widget _attendanceCard() {
    const green = Color(0xFF4ADE80);
    final riders = _ride.riders.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    return _card(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Who came today',
                  style: TextStyle(
                    color: _navy,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: const Color(0xFF102A1E),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  child: Text(
                    '${riders.length} checked in',
                    style: const TextStyle(
                      color: Color(0xFF4ADE80),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          AnimatedSize(
            duration: _motion,
            curve: Curves.easeInOut,
            alignment: Alignment.topCenter,
            child: riders.isEmpty
                ? const Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Text('No one has checked in yet.'),
                    ),
                  )
                : Column(
                    children: [
                      for (final entry in riders)
                        Padding(
                          key: ValueKey(entry.key),
                          padding: const EdgeInsets.symmetric(vertical: 7),
                          child: Row(
                            children: [
                              const Icon(Icons.check_circle, color: green),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      entry.key == _rider
                                          ? '$_profileName (you)'
                                          : _memberName(_ride, entry.key),
                                      style: const TextStyle(
                                        color: _navy,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const Text(
                                      'Came today',
                                      style: TextStyle(
                                        color: green,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  entry.key == _rider
                                      ? 'Payer'
                                      : _statusLabel(entry.value),
                                  textAlign: TextAlign.end,
                                  style: const TextStyle(
                                    color: _mutedText,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Duration get _motion => MediaQuery.disableAnimationsOf(context)
      ? Duration.zero
      : const Duration(milliseconds: 240);

  Widget _rideTotals() {
    final ride = _ride;
    return _card(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _heading('Ride totals'),
          Row(
            children: [
              Expanded(child: _metric('${ride.riders.length}', 'Coming')),
              Expanded(child: _metric('₹${ride.totalFare}', 'Total fare')),
              Expanded(child: _metric('₹${ride.collected}', 'Collected')),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            ride.payer == null
                ? '₹$_fare per rider · Waiting for a payer'
                : '₹${ride.expected - ride.collected} still due to ${ride.payer}',
          ),
        ],
      ),
    );
  }

  Widget _metric(String value, String label) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      AnimatedSwitcher(
        duration: _motion,
        child: Text(
          value,
          key: ValueKey(value),
          style: const TextStyle(
            color: _navy,
            fontSize: 23,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      Text(label),
    ],
  );
  String _statusLabel(_Payment payment) => switch (payment) {
    _Payment.pending => '₹20 pending',
    _Payment.checkout => 'Checkout in progress',
    _Payment.reported => 'Awaiting confirmation',
    _Payment.paid => 'Paid · ₹20',
  };

  List<Widget> _payerCards() => [
    _payerBanner(),
    if (_isPayer) _rideTotals(),
    if (_isPayer)
      _card(
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Receiving UPI ID'),
          subtitle: Text(
            _ride.payerUpiId ?? 'Add your UPI ID so riders can pay you.',
          ),
          trailing: TextButton(
            onPressed: _setPayerUpiId,
            child: Text(_ride.payerUpiId == null ? 'Add' : 'Edit'),
          ),
        ),
      ),
    _heading('Track payments'),
    if (_ride.payer == null)
      _card(
        FilledButton(onPressed: _claim, child: const Text('I’m paying today')),
      )
    else if (!_isPayer)
      _card(Text('${_ride.payer} can confirm payments for this ride.'))
    else if (_ride.riders.length == 1)
      _card(const Text('Payments will appear as friends check in.')),
    if (_isPayer)
      for (final entry in _ride.riders.entries.where(
        (entry) => entry.key != _rider,
      ))
        _card(
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _memberName(_ride, entry.key),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    Text(
                      _statusLabel(entry.value),
                      style: TextStyle(
                        color: entry.value == _Payment.paid
                            ? const Color(0xFF107447)
                            : _cobalt,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                entry.value == _Payment.paid
                    ? Icons.check_circle
                    : Icons.schedule,
                color: entry.value == _Payment.paid
                    ? const Color(0xFF107447)
                    : _cobalt,
              ),
            ],
          ),
        ),
  ];

  Future<void> _selectHistoryDate(List<String> days) async {
    final today = DateTime.parse(_today);
    final earliest = days.isEmpty ? today : DateTime.parse(days.last);
    final yearAgo = DateTime(today.year - 1, today.month, today.day);
    final first = earliest.isBefore(yearAgo) ? earliest : yearAgo;
    final previous = _historyDate;
    final initial =
        previous != null &&
            !previous.isAfter(today) &&
            !previous.isBefore(first)
        ? previous
        : today;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: today,
      helpText: 'Find a ride by date',
    );
    if (!mounted || picked == null) return;
    setState(() {
      _historyDate = picked;
      _rides.clear();
      _historyCursor = null;
    });
    await _run(() => _loadHistory());
  }

  List<Widget> _history() {
    final days = _rides.keys.where((day) {
      final ride = _rides[day]!;
      return ride.isPayer || ride.checkedIn;
    }).toList()..sort((a, b) => b.compareTo(a));

    final date = _historyDate;
    final dateKey = date == null ? null : DateFormat('yyyy-MM-dd').format(date);
    final visibleDays = dateKey == null
        ? days
        : days.where((day) => day == dateKey);
    return [
      _heading('Ride history'),
      Wrap(
        spacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          OutlinedButton.icon(
            onPressed: _busy ? null : () => _selectHistoryDate(days),
            icon: const Icon(Icons.calendar_month_outlined),
            label: Text(
              date == null
                  ? 'Choose date'
                  : DateFormat('MMM d, yyyy').format(date),
            ),
          ),
          if (date != null)
            TextButton(
              onPressed: _busy
                  ? null
                  : () {
                      setState(() {
                        _historyDate = null;
                        _historyCursor = null;
                        _rides.clear();
                      });
                      _run(() => _loadHistory());
                    },
              child: const Text('Show all dates'),
            ),
        ],
      ),
      const SizedBox(height: 12),
      if (visibleDays.isEmpty)
        _card(
          Text(
            date == null
                ? 'Your rides will appear after you check in.'
                : 'You have no saved ride on this date.',
          ),
        ),
      OutlinedButton.icon(
        onPressed: _busy ? null : _openWeeklyPayments,
        icon: const Icon(Icons.payments_outlined),
        label: const Text('Weekly payments'),
      ),
      for (final day in visibleDays) _historyDay(day, _rides[day]!),
      if (_historyCursor != null)
        TextButton(
          onPressed: _busy ? null : () => _run(() => _loadHistory(more: true)),
          child: const Text('Load older rides'),
        ),
    ];
  }

  Widget _historyDay(String date, _Ride ride) {
    final title = DateFormat('EEE, MMM d, yyyy').format(DateTime.parse(date));
    final payer = ride.payer;
    if (!ride.isPayer) {
      final isDone = ride.payment == _Payment.paid;
      return _card(
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          subtitle: Text(
            payer == null
                ? 'You checked in · Payer not assigned'
                : 'You checked in · Payee: $payer',
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                isDone ? Icons.check_circle : Icons.cancel_outlined,
                size: 18,
                color: isDone
                    ? const Color(0xFF107447)
                    : const Color(0xFFBA303B),
              ),
              const SizedBox(width: 4),
              Text(
                _statusLabel(ride.payment ?? _Payment.pending),
                style: TextStyle(
                  color: isDone
                      ? const Color(0xFF107447)
                      : const Color(0xFFBA303B),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final outstanding = ride.expected - ride.collected;
    final riders = ride.riders.entries.toList()
      ..sort((a, b) {
        final statusOrder = a.value.index.compareTo(b.value.index);
        return statusOrder == 0 ? a.key.compareTo(b.key) : statusOrder;
      });

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        key: PageStorageKey(('ride-history', date, _rider)),
        onExpansionChanged: (expanded) {
          final id = ride.id;
          if (!expanded || id == null) return;
          _run(() async {
            final detail = await _api.get('/rides/${Uri.encodeComponent(id)}');
            if (mounted) setState(() => _rides[date] = _Ride(detail));
          });
        },
        leading: const Icon(Icons.calendar_today_outlined, color: _navy),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
        subtitle: Text(
          '${ride.riders.length} came · ₹${ride.totalFare} total fare\n'
          '₹${ride.collected} collected · ₹$outstanding still due',
        ),
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        children: [
          const Divider(),
          _heading('Who came and paid'),
          for (final entry in riders)
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              leading: const Icon(Icons.check_circle, color: Color(0xFF107447)),
              title: Text(_memberName(ride, entry.key)),
              subtitle: const Text('Came that day'),
              trailing: Text(
                entry.key == _rider
                    ? 'Payer'
                    : switch (entry.value) {
                        _Payment.pending => 'Not done · ₹20',
                        _Payment.checkout => 'Checkout in progress',
                        _Payment.reported => 'Awaiting confirmation',
                        _Payment.paid => 'Paid · ₹20',
                      },
                style: TextStyle(
                  color: entry.key == _rider
                      ? _navy
                      : entry.value == _Payment.paid
                      ? const Color(0xFF107447)
                      : const Color(0xFFBA303B),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
        ],
      ),
    );
  }

  List<Widget> _notifications() => [
    Row(
      children: [
        Expanded(child: _heading('Notifications')),
        if (_unread > 0)
          TextButton(
            onPressed: _busy
                ? null
                : () => _run(() async {
                    await _api.request('POST', '/notifications/read-all');
                    if (!mounted) return;
                    setState(() {
                      _unread = 0;
                      _alerts = [
                        for (final alert in _alerts) {...alert, 'read': true},
                      ];
                    });
                    await _loadInbox();
                  }),
            child: const Text('Mark all read'),
          ),
      ],
    ),
    if (_myAlerts.isEmpty)
      _card(const Text('Ride and payment alerts will appear here.')),
    for (final alert in _myAlerts)
      _card(
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(
            alert['read'] == true
                ? Icons.notifications_outlined
                : Icons.notifications_active,
            color: _navy,
          ),
          title: Text(alert['message'] as String),
          subtitle: Text(
            DateFormat('MMM d · h:mm a')
                .format(DateTime.parse(alert['createdAt'] as String).toLocal()),
          ),
          onTap: alert['read'] == true || _busy
              ? null
              : () => _run(() async {
                  final id = alert['id'] as String;
                  await _api.request(
                    'PATCH',
                    '/notifications/${Uri.encodeComponent(id)}',
                  );
                  if (!mounted) return;
                  setState(
                    () => _alerts = [
                      for (final item in _alerts)
                        if (item['id'] == id) {...item, 'read': true} else item,
                    ],
                  );
                  await _loadInbox();
                }),
        ),
      ),
    if (_alertCursor != null)
      TextButton(
        onPressed: _busy ? null : () => _run(() => _loadInbox(more: true)),
        child: const Text('Load older alerts'),
      ),
  ];
}
