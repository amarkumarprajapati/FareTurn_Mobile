import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import 'data/connect_api.dart';
import 'ride_loading.dart';
import 'support_screen.dart';

class WeeklyPayments extends StatefulWidget {
  const WeeklyPayments({
    super.key,
    required this.api,
    required this.groupPath,
    required this.today,
  });
  final ConnectApi api;
  final String groupPath;
  final String today;
  @override
  State<WeeklyPayments> createState() => _WeeklyPaymentsState();
}

class _WeeklyPaymentsState extends State<WeeklyPayments>
    with WidgetsBindingObserver {
  late DateTime monday;
  List<Json> rides = [];
  final selected = <String>{};
  Map<String, Json> bills = {};
  String? message;
  bool busy = false;
  bool checking = false;
  int requestVersion = 0;
  Timer? timer;
  DateTime get today => DateTime.parse(widget.today);
  String iso(DateTime date) => DateFormat('yyyy-MM-dd').format(date);
  DateTime start(DateTime day) =>
      DateTime(day.year, day.month, day.day - day.weekday + 1);

  @override
  void initState() {
    super.initState();
    monday = start(today);
    WidgetsBinding.instance.addObserver(this);
    unawaited(load());
  }

  @override
  void dispose() {
    timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !busy) {
      unawaited(load());
    } else if (state != AppLifecycleState.resumed) {
      timer?.cancel();
    }
  }

  Future<List<Json>> fetchWeek() async {
    final data = await widget.api.get(
      '${widget.groupPath}/rides',
      query: {
        'from': iso(monday),
        'to': iso(monday.add(const Duration(days: 6))),
      },
    );
    return (data['rides'] as List)
        .cast<Json>()
        .where((r) => r['checkedIn'] == true && r['totals'] == null)
        .toList()
      ..sort((a, b) => (a['date'] as String).compareTo(b['date'] as String));
  }

  Future<void> load({bool clear = false, bool background = false}) async {
    if (busy) return;
    if (background && checking) return;
    final week = monday;
    final version = background ? requestVersion : ++requestVersion;
    if (background) {
      checking = true;
    } else {
      setState(() {
        busy = true;
        if (clear) {
          selected.clear();
          rides = [];
          bills = {};
          message = null;
        }
      });
    }
    timer?.cancel();
    try {
      var rows = await fetchWeek();
      final pending = <String, Json>{};
      var success = false;
      if (!mounted || monday != week || version != requestVersion) return;
      if (!background) setState(() => rides = rows);
      for (final id
          in rows
              .where((r) => r['paymentStatus'] == 'checkout')
              .map((r) => r['payment']['weeklyId'] as String)
              .toSet()) {
        final bill = await widget.api.request(
          'POST',
          '/weekly-payments/$id/status',
        );
        if (bill['status'] == 'confirmed') {
          success = true;
        } else {
          pending[id] = bill;
        }
      }
      if (!mounted || monday != week || version != requestVersion) return;
      if (success) rows = await fetchWeek();
      if (!mounted || monday != week || version != requestVersion) return;
      setState(() {
        rides = rows;
        bills = pending;
        selected.retainAll(
          rows
              .where((r) => r['paymentStatus'] == 'pending')
              .map((r) => r['date'] as String),
        );
        if (success) {
          message = 'Payment successful. Your selected rides are paid.';
        }
      });
    } catch (e) {
      if (mounted && !background) setState(() => message = e.toString());
    } finally {
      if (background) checking = false;
      if (mounted) {
        if (!background) setState(() => busy = false);
        if (!busy) scheduleCheck();
      }
    }
  }

  void scheduleCheck() {
    timer?.cancel();
    if ((bills.isNotEmpty ||
            rides.any((r) => r['paymentStatus'] == 'checkout')) &&
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
      timer = Timer(const Duration(seconds: 8), () => load(background: true));
    }
  }

  Future<void> checkout([Json? existing]) async {
    if (busy) return;
    requestVersion++;
    timer?.cancel();
    setState(() {
      busy = true;
      message = null;
    });
    try {
      final bill =
          existing ??
          await widget.api.request(
            'POST',
            '${widget.groupPath}/weekly-payments',
            data: {'dates': selected.toList()..sort()},
          );
      if (!mounted) return;
      final uri = widget.api.checkoutUri(bill['checkoutPath'] as String);
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        throw const ConnectError(
          'Could not open checkout. Tap Resume checkout to retry.',
        );
      }
    } catch (e) {
      if (mounted) setState(() => message = e.toString());
    } finally {
      if (mounted) {
        setState(() => busy = false);
        await load();
      }
    }
  }

  void move(int weeks) {
    monday = monday.add(Duration(days: 7 * weeks));
    unawaited(load(clear: true));
  }

  Future<void> pick() async {
    final date = await showDatePicker(
      context: context,
      initialDate: monday,
      firstDate: DateTime(2000),
      lastDate: today,
    );
    if (date != null && mounted) {
      monday = start(date);
      await load(clear: true);
    }
  }

  String status(Json r) => switch (r['paymentStatus']) {
    'confirmed' => 'Paid',
    'reported' => 'Awaiting confirmation',
    'checkout' => 'Checkout in progress',
    'pending' => '₹20 due',
    _ => 'Waiting for payer',
  };
  @override
  Widget build(BuildContext context) {
    final fmt = DateFormat('MMM d');
    return Scaffold(
      appBar: AppBar(
        title: const Text('Weekly payments'),
        actions: [
          IconButton(
            tooltip: 'Help & feedback',
            icon: const Icon(Icons.help_outline),
            onPressed: () => SupportScreen.show(context, widget.api),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: 'Previous week',
                  onPressed: busy ? null : () => move(-1),
                  icon: const Icon(Icons.chevron_left),
                ),
                Expanded(
                  child: TextButton.icon(
                    onPressed: busy ? null : pick,
                    icon: const Icon(Icons.calendar_month),
                    label: Text(
                      '${fmt.format(monday)} – ${fmt.format(monday.add(const Duration(days: 6)))}',
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Next week',
                  onPressed: busy || !monday.isBefore(start(today))
                      ? null
                      : () => move(1),
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
            if (busy && rides.isEmpty)
              const RideLoading(label: 'Loading ride dates…')
            else if (busy && !MediaQuery.disableAnimationsOf(context))
              const LinearProgressIndicator(),
            if (message != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(message!),
              ),
            if (rides.isEmpty && !busy)
              const ListTile(title: Text('No rides to reimburse this week.')),
            for (final r in rides)
              CheckboxListTile(
                value:
                    selected.contains(r['date']) ||
                    r['paymentStatus'] == 'confirmed',
                title: Text(
                  DateFormat('EEE, MMM d')
                      .format(DateTime.parse(r['date'] as String)),
                ),
                subtitle: Text(
                  [
                    if (r['payer'] != null) r['payer']['name'],
                    status(r),
                  ].join(' · '),
                ),
                onChanged: busy || r['paymentStatus'] != 'pending'
                    ? null
                    : (on) => setState(() {
                        if (on == true) {
                          selected.add(r['date'] as String);
                        } else {
                          selected.remove(r['date']);
                        }
                      }),
              ),
            if (rides.any((r) => r['paymentStatus'] == 'pending'))
              FilledButton(
                onPressed: busy || selected.isEmpty ? null : () => checkout(),
                child: Text('Pay now · ₹${selected.length * 20}'),
              ),
            for (final b in bills.values)
              ListTile(
                title: Text(
                  '₹${(b['amountPaise'] as int) ~/ 100} weekly payment',
                ),
                subtitle: Text(switch (b['status']) {
                  'processing' =>
                    'Payment received. Verifying volunteer transfers.',
                  'transfer_review' => 'Transfer needs operator review. Your payment was received.',
                  _ => 'Awaiting payment',
                }),
                trailing: b['status'] == 'checkout'
                    ? TextButton(
                        onPressed: busy ? null : () => checkout(b),
                        child: const Text('Resume checkout'),
                      )
                    : null,
              ),
            TextButton.icon(
              onPressed: busy ? null : () => load(),
              icon: const Icon(Icons.refresh),
              label: const Text('Refresh status'),
            ),
          ],
        ),
      ),
    );
  }
}
