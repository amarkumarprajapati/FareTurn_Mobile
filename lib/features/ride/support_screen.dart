import 'package:flutter/material.dart';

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
    'How do I join a group?': 'Sign in, open the menu, and choose Join group. Ask your group owner for an invite code.',
    'How do I check in for a ride?': 'Open Today and tap Mark I’m riding. The rider covering the fare can choose I’m paying today.',
    'How does weekly payment work?': 'Open Weekly payments from Today or History. Select the dates you owe for at ₹20 each and tap Pay now. Return to the app after checkout to check the status.',
    'I paid. Why is it still pending?': 'Open the same week and tap Refresh status. Verification checks both your payment and transfers to the volunteers. If you already paid, check the status before trying another payment.',
    'How do I change my receiving UPI ID?': 'On a ride where you’re the payer, open Payer and tap Edit next to Receiving UPI ID. The saved ID is reused on later rides.',
  };

  final _form = GlobalKey<FormState>();
  final _message = TextEditingController();
  final _email = TextEditingController();
  String? _topic;
  String? _error;
  String? _reference;
  bool _sending = false;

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
    return Scaffold(
      appBar: AppBar(title: const Text('Help & feedback')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text('Need help?', style: theme.textTheme.headlineMedium),
                const SizedBox(height: 12),
                for (final entry in _questions.entries)
                  Card(
                    child: ExpansionTile(
                      title: Text(entry.key),
                      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      expandedAlignment: Alignment.centerLeft,
                      children: [Text(entry.value)],
                    ),
                  ),
                const SizedBox(height: 24),
                Text('Send feedback', style: theme.textTheme.titleLarge),
                const SizedBox(height: 8),
                const Text(
                  'Tell us what happened or what you’d like improved. Leave an email if you’d like a reply. Keep passwords and UPI PINs out of your message.',
                ),
                const SizedBox(height: 16),
                Form(
                  key: _form,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      DropdownButtonFormField<String>(
                        initialValue: _topic,
                        decoration: const InputDecoration(labelText: 'Topic'),
                        items: [
                          for (final entry in _topics.entries)
                            DropdownMenuItem(
                              value: entry.key,
                              child: Text(entry.value),
                            ),
                        ],
                        onChanged: _sending ? null : (value) => _topic = value,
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
                        decoration: const InputDecoration(labelText: 'Message'),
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
                                  RegExp(r'^[^\s@]+@[^\s@]+$').hasMatch(email)
                              ? null
                              : 'Enter a valid email address.';
                        },
                      ),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        onPressed: _sending ? null : _send,
                        icon: _sending
                            ? const SizedBox.square(
                                dimension: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.send_outlined),
                        label: Text(_sending ? 'Sending…' : 'Send feedback'),
                      ),
                      AnimatedSize(
                        duration: MediaQuery.disableAnimationsOf(context)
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
        ),
      ),
    );
  }
}
