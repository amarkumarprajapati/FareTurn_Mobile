import 'package:flutter/material.dart';

import '../../app/theme/app_theme.dart';
import 'data/connect_api.dart';

class SupportScreen extends StatefulWidget {
  const SupportScreen({super.key, required this.api});

  final ConnectApi api;

  static Future<void> show(BuildContext context, ConnectApi api) {
    return Navigator.of(context)
        .push<void>(MaterialPageRoute(builder: (_) => SupportScreen(api: api)));
  }

  @override
  State<SupportScreen> createState() => _SupportScreenState();
}

class _SupportScreenState extends State<SupportScreen> {
  static const _topics = {
    'account': 'Account & sign-in',
    'rides': 'Groups & rides',
    'payments': 'Payments',
    'suggestion': 'Feature suggestion',
    'other': 'Something else',
  };

  static const _questions = {
    'How do I join a group?':
        'Sign in, open the menu, and choose Join group. Ask your group owner for an invite code.',
    'How do I check in for a ride?':
        'Open Today and tap Mark I’m riding. The rider covering the fare can choose I’m paying today.',
    'How does weekly payment work?':
        'Open Weekly payments from Today or History. Select the dates you owe for at ₹20 each and tap Pay now. Return to the app after checkout to check the status.',
    'I paid. Why is it still pending?':
        'Open the same week and tap Refresh status. Verification checks both your payment and transfers to the volunteers. If you already paid, check the status before trying another payment.',
    'How do I change my receiving UPI ID?':
        'On a ride where you’re the payer, open Payer → Payment setup to upload a UPI QR or edit the destination. The saved destination is reused on later rides.',
  };

  final _form = GlobalKey<FormState>();
  final _message = TextEditingController();
  final _email = TextEditingController();
  String? _topic;
  String? _error;
  String? _reference;
  bool _sending = false;
  int? _openIndex = 0;

  @override
  void dispose() {
    _message.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_sending || _form.currentState?.validate() != true) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _sending = true;
      _error = null;
      _reference = null;
    });
    try {
      final receipt = await widget.api.request(
        'POST',
        '/feedback',
        authenticated: false,
        data: {
          'category': _topic,
          'message': _message.text.trim(),
          'email': _email.text.trim(),
          'source': 'app',
        },
      );
      if (!mounted) return;
      _message.clear();
      setState(() => _reference = receipt['id'] as String);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    final entries = _questions.entries.toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Help & feedback')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Need help?',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.3,
                            ),
                          ),
                          const SizedBox(height: 3),
                          const Text(
                            'Quick answers for groups, rides & payments',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: AppColors.primary.withValues(alpha: 0.3),
                        ),
                      ),
                      child: const Icon(
                        Icons.help_outline_rounded,
                        color: AppColors.primaryBright,
                        size: 22,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                for (var i = 0; i < entries.length; i++) ...[
                  _HelpFaqCard(
                    question: entries[i].key,
                    answer: entries[i].value,
                    expanded: _openIndex == i,
                    disableAnim: disableAnim,
                    onTap: () {
                      setState(() {
                        _openIndex = _openIndex == i ? null : i;
                      });
                    },
                  ),
                  if (i < entries.length - 1) const SizedBox(height: 12),
                ],
                const SizedBox(height: 28),
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Send feedback',
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Tell us what happened or what you’d like improved. Leave an email if you’d like a reply. Keep passwords and UPI PINs out of your message.',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 13,
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Form(
                        key: _form,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            DropdownButtonFormField<String>(
                              initialValue: _topic,
                              decoration: const InputDecoration(
                                labelText: 'Topic',
                              ),
                              items: [
                                for (final entry in _topics.entries)
                                  DropdownMenuItem(
                                    value: entry.key,
                                    child: Text(entry.value),
                                  ),
                              ],
                              onChanged: _sending
                                  ? null
                                  : (value) => _topic = value,
                              validator: (value) =>
                                  value == null ? 'Choose a topic.' : null,
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _message,
                              readOnly: _sending,
                              minLines: 3,
                              maxLines: 6,
                              maxLength: 1500,
                              decoration: const InputDecoration(
                                labelText: 'Message',
                              ),
                              validator: (value) =>
                                  (value?.trim().runes.length ?? 0) < 10
                                  ? 'Enter at least 10 characters.'
                                  : null,
                            ),
                            const SizedBox(height: 8),
                            TextFormField(
                              controller: _email,
                              readOnly: _sending,
                              keyboardType: TextInputType.emailAddress,
                              autocorrect: false,
                              decoration: const InputDecoration(
                                labelText: 'Email (optional)',
                              ),
                              validator: (value) {
                                final email = value?.trim() ?? '';
                                return email.isEmpty ||
                                        RegExp(r'^[^\s@]+@[^\s@]+$')
                                            .hasMatch(email)
                                    ? null
                                    : 'Enter a valid email address.';
                              },
                            ),
                            const SizedBox(height: 16),
                            FilledButton.icon(
                              style: FilledButton.styleFrom(
                                minimumSize: const Size.fromHeight(50),
                              ),
                              onPressed: _sending ? null : _send,
                              icon: _sending
                                  ? const SizedBox.square(
                                      dimension: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.send_rounded, size: 18),
                              label: Text(
                                _sending ? 'Sending…' : 'Send feedback',
                              ),
                            ),
                            AnimatedSize(
                              duration: disableAnim
                                  ? Duration.zero
                                  : const Duration(milliseconds: 180),
                              child: Semantics(
                                liveRegion: true,
                                child: _reference == null && _error == null
                                    ? const SizedBox.shrink()
                                    : Padding(
                                        padding: const EdgeInsets.only(top: 12),
                                        child: SelectableText(
                                          _error ??
                                              'Feedback sent. Reference $_reference',
                                          style: TextStyle(
                                            color: _error == null
                                                ? theme.colorScheme.primary
                                                : theme.colorScheme.error,
                                          ),
                                        ),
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
          ),
        ),
      ),
    );
  }
}

class _HelpFaqCard extends StatelessWidget {
  const _HelpFaqCard({
    required this.question,
    required this.answer,
    required this.expanded,
    required this.disableAnim,
    required this.onTap,
  });

  final String question;
  final String answer;
  final bool expanded;
  final bool disableAnim;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: disableAnim ? Duration.zero : const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: expanded ? const Color(0xFF10192B) : AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: expanded
              ? AppColors.primary.withValues(alpha: 0.42)
              : AppColors.border,
        ),
        boxShadow: expanded
            ? [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.08),
                  blurRadius: 16,
                  offset: const Offset(0, 5),
                ),
              ]
            : const [],
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          splashColor: AppColors.primary.withValues(alpha: 0.09),
          highlightColor: AppColors.primary.withValues(alpha: 0.04),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 15, 14, 15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        question,
                        style: TextStyle(
                          color: expanded
                              ? AppColors.textPrimary
                              : AppColors.textPrimary.withValues(alpha: 0.92),
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          height: 1.3,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: expanded
                            ? AppColors.primary.withValues(alpha: 0.14)
                            : AppColors.surfaceAlt,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: expanded
                              ? AppColors.primary.withValues(alpha: 0.35)
                              : AppColors.border,
                        ),
                      ),
                      child: AnimatedRotation(
                        turns: expanded ? 0.5 : 0.0,
                        duration: disableAnim
                            ? Duration.zero
                            : const Duration(milliseconds: 220),
                        curve: Curves.easeOutCubic,
                        child: Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 19,
                          color: expanded
                              ? AppColors.primaryBright
                              : AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
                AnimatedSize(
                  duration: disableAnim
                      ? Duration.zero
                      : const Duration(milliseconds: 240),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.topCenter,
                  child: !expanded
                      ? const SizedBox.shrink()
                      : Padding(
                          padding: const EdgeInsets.only(top: 12, right: 6),
                          child: Text(
                            answer,
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 13.5,
                              height: 1.5,
                            ),
                          ),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
