import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/constants/app_config.dart';
import '../../app/theme/app_theme.dart';

String buildGroupInviteMessage({
  required String groupName,
  required String code,
  required bool permanent,
  DateTime? expiresAt,
}) {
  final validityLine = permanent || expiresAt == null
      ? 'This invite code never expires.'
      : 'Valid until ${DateFormat('MMM d, h:mm a').format(expiresAt.toLocal())}.';
  return 'Join my FareTurn bus group: $groupName\n'
      'Invite code: $code\n'
      '$validityLine\n'
      'Open FareTurn: ${AppConfig.websiteUrl}';
}

Future<void> showGroupInviteSheet({
  required BuildContext context,
  required String groupName,
  required String code,
  required bool permanent,
  DateTime? expiresAt,
  required ValueChanged<String> onFeedback,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => _GroupInviteSheet(
      groupName: groupName,
      code: code,
      permanent: permanent,
      expiresAt: expiresAt,
      onFeedback: onFeedback,
    ),
  );
}

class _GroupInviteSheet extends StatefulWidget {
  const _GroupInviteSheet({
    required this.groupName,
    required this.code,
    required this.permanent,
    required this.expiresAt,
    required this.onFeedback,
  });

  final String groupName;
  final String code;
  final bool permanent;
  final DateTime? expiresAt;
  final ValueChanged<String> onFeedback;

  @override
  State<_GroupInviteSheet> createState() => _GroupInviteSheetState();
}

class _GroupInviteSheetState extends State<_GroupInviteSheet> {
  bool _copiedCode = false;
  bool _copiedMessage = false;

  String get _shareMessage => buildGroupInviteMessage(
    groupName: widget.groupName,
    code: widget.code,
    permanent: widget.permanent,
    expiresAt: widget.expiresAt,
  );

  String get _formattedCode {
    final code = widget.code;
    if (code.length == 10 && !code.contains('-')) {
      return '${code.substring(0, 5)}-${code.substring(5)}';
    }
    return code;
  }

  Future<void> _copyCode() async {
    await Clipboard.setData(ClipboardData(text: widget.code));
    if (!mounted) return;
    setState(() => _copiedCode = true);
    widget.onFeedback('Invite code copied.');
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copiedCode = false);
    });
  }

  Future<void> _copyMessage() async {
    await Clipboard.setData(ClipboardData(text: _shareMessage));
    if (!mounted) return;
    setState(() => _copiedMessage = true);
    widget.onFeedback('Invite message copied.');
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copiedMessage = false);
    });
  }

  Future<void> _shareOnWhatsApp() async {
    final uri = Uri.parse(
      'https://wa.me/?text=${Uri.encodeComponent(_shareMessage)}',
    );
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched) {
      await _copyMessage();
      widget.onFeedback('Invite message copied — paste it to share!');
    }
  }

  Future<void> _openWebsite() async {
    final uri = Uri.parse(AppConfig.websiteUrl);
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched) {
      await Clipboard.setData(const ClipboardData(text: AppConfig.websiteUrl));
      if (mounted) widget.onFeedback('Website link copied.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final bottomPad = MediaQuery.paddingOf(context).bottom;
    final isPermanent = widget.permanent || widget.expiresAt == null;

    return Container(
      margin: EdgeInsets.only(bottom: bottomInset),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(
          top: BorderSide(color: AppColors.border),
          left: BorderSide(color: AppColors.border),
          right: BorderSide(color: AppColors.border),
        ),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, 12, 20, bottomPad > 0 ? 14 : 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AppColors.primary.withValues(alpha: 0.35),
                      ),
                    ),
                    child: const Icon(
                      Icons.group_add_rounded,
                      color: AppColors.primaryBright,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Invite riders',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          widget.groupName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.primaryBright,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(
                      Icons.close_rounded,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF1A170D), Color(0xFF111A2D)],
                  ),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: AppColors.primary.withValues(alpha: 0.38),
                  ),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: isPermanent
                                ? AppColors.successBg
                                : AppColors.primary.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: isPermanent
                                  ? AppColors.success.withValues(alpha: 0.35)
                                  : AppColors.primary.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                isPermanent
                                    ? Icons.all_inclusive_rounded
                                    : Icons.schedule_rounded,
                                size: 13,
                                color: isPermanent
                                    ? AppColors.success
                                    : AppColors.primaryBright,
                              ),
                              const SizedBox(width: 5),
                              Flexible(
                                child: Text(
                                  isPermanent
                                      ? 'Permanent · Never expires'
                                      : 'Expires ${DateFormat('MMM d, h:mm a').format(widget.expiresAt!.toLocal())}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: isPermanent
                                        ? AppColors.success
                                        : AppColors.primaryBright,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SelectableText(
                      _formattedCode,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: widget.code.length > 16 ? 13.5 : 26,
                        fontWeight: FontWeight.w800,
                        letterSpacing: widget.code.length > 16 ? 0.5 : 2.2,
                        fontFamily: 'monospace',
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      isPermanent
                          ? 'Anyone with this code can join ${widget.groupName}'
                          : 'Share this code with your friend to join',
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Material(
                color: AppColors.surfaceAlt,
                borderRadius: BorderRadius.circular(14),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: _openWebsite,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: const Icon(
                            Icons.language_rounded,
                            size: 18,
                            color: AppColors.primaryBright,
                          ),
                        ),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Website link',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              Text(
                                AppConfig.websiteUrl,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: AppColors.textPrimary,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Copy website link',
                          visualDensity: VisualDensity.compact,
                          onPressed: () async {
                            await Clipboard.setData(
                              const ClipboardData(text: AppConfig.websiteUrl),
                            );
                            if (mounted) {
                              widget.onFeedback('Website link copied.');
                            }
                          },
                          icon: const Icon(
                            Icons.copy_rounded,
                            size: 17,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF0A101D),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'SHARE MESSAGE PREVIEW',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.7,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _shareMessage,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 12.5,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(50),
                ),
                onPressed: _shareOnWhatsApp,
                icon: const Icon(Icons.share_rounded, size: 19),
                label: const Text(
                  'Share invite',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _copyCode,
                      icon: AnimatedSwitcher(
                        duration: disableAnim
                            ? Duration.zero
                            : const Duration(milliseconds: 180),
                        child: Icon(
                          _copiedCode
                              ? Icons.check_rounded
                              : Icons.copy_rounded,
                          key: ValueKey(_copiedCode),
                          size: 17,
                          color: _copiedCode
                              ? AppColors.success
                              : AppColors.textPrimary,
                        ),
                      ),
                      label: Text(
                        _copiedCode ? 'Copied!' : 'Copy code',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _copyMessage,
                      icon: AnimatedSwitcher(
                        duration: disableAnim
                            ? Duration.zero
                            : const Duration(milliseconds: 180),
                        child: Icon(
                          _copiedMessage
                              ? Icons.check_rounded
                              : Icons.article_outlined,
                          key: ValueKey(_copiedMessage),
                          size: 17,
                          color: _copiedMessage
                              ? AppColors.success
                              : AppColors.textPrimary,
                        ),
                      ),
                      label: Text(
                        _copiedMessage ? 'Copied!' : 'Copy invite',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
