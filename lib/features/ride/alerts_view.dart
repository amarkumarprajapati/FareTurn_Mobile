import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../app/theme/app_theme.dart';

class AlertItem {
  const AlertItem({
    required this.id,
    required this.type,
    required this.message,
    required this.createdAt,
    required this.read,
  });

  final String id;
  final String type;
  final String message;
  final DateTime createdAt;
  final bool read;
}

class AlertsView extends StatefulWidget {
  const AlertsView({
    super.key,
    required this.items,
    required this.unreadCount,
    required this.busy,
    required this.hasMore,
    required this.onMarkRead,
    required this.onMarkAllRead,
    required this.onLoadMore,
  });

  final List<AlertItem> items;
  final int unreadCount;
  final bool busy;
  final bool hasMore;
  final ValueChanged<AlertItem> onMarkRead;
  final VoidCallback onMarkAllRead;
  final VoidCallback onLoadMore;

  @override
  State<AlertsView> createState() => _AlertsViewState();
}

class _AlertsViewState extends State<AlertsView> {
  bool _unreadOnly = false;

  @override
  Widget build(BuildContext context) {
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    final visible = _unreadOnly
        ? widget.items.where((item) => !item.read).toList()
        : widget.items;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _AlertsHeader(
          unreadCount: widget.unreadCount,
          totalCount: widget.items.length,
        ),
        AnimatedSize(
          duration: disableAnim
              ? Duration.zero
              : const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: widget.items.isEmpty
              ? const SizedBox.shrink()
              : Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: _AlertsToolbar(
                    unreadOnly: _unreadOnly,
                    unreadCount: widget.unreadCount,
                    busy: widget.busy,
                    onFilterChanged: (value) {
                      if (_unreadOnly != value) {
                        setState(() => _unreadOnly = value);
                      }
                    },
                    onMarkAllRead: widget.onMarkAllRead,
                  ),
                ),
        ),
        const SizedBox(height: 16),
        if (visible.isEmpty)
          _AlertStaggerIn(
            index: 0,
            disableAnim: disableAnim,
            child: _EmptyAlertsCard(
              filteredUnread: _unreadOnly && widget.items.isNotEmpty,
              onShowAll: () => setState(() => _unreadOnly = false),
            ),
          )
        else
          for (var i = 0; i < visible.length; i++) ...[
            _AlertStaggerIn(
              key: ValueKey('alert-stagger-${visible[i].id}'),
              index: i.clamp(0, 6),
              disableAnim: disableAnim,
              child: _AlertCard(
                key: ValueKey('alert-card-${visible[i].id}'),
                item: visible[i],
                busy: widget.busy,
                disableAnim: disableAnim,
                onTap: () => widget.onMarkRead(visible[i]),
              ),
            ),
            if (i < visible.length - 1) const SizedBox(height: 10),
          ],
        if (widget.hasMore) ...[
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: widget.busy ? null : widget.onLoadMore,
            icon: widget.busy
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.expand_more_rounded, size: 20),
            label: Text(widget.busy ? 'Loading…' : 'Load older alerts'),
          ),
        ],
        const SizedBox(height: 8),
      ],
    );
  }
}

class _AlertsHeader extends StatelessWidget {
  const _AlertsHeader({
    required this.unreadCount,
    required this.totalCount,
  });

  final int unreadCount;
  final int totalCount;

  @override
  Widget build(BuildContext context) {
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    final subtitle = unreadCount > 0
        ? '$unreadCount unread ${unreadCount == 1 ? 'alert' : 'alerts'}'
        : totalCount == 0
        ? 'Ride and payment updates'
        : 'All caught up';

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Alerts',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                  height: 1.15,
                ),
              ),
              const SizedBox(height: 3),
              AnimatedSwitcher(
                duration: disableAnim
                    ? Duration.zero
                    : const Duration(milliseconds: 200),
                layoutBuilder: (currentChild, previousChildren) => Stack(
                  alignment: Alignment.centerLeft,
                  children: [...previousChildren, ?currentChild],
                ),
                child: Text(
                  subtitle,
                  key: ValueKey(subtitle),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: unreadCount > 0
                        ? AppColors.primaryBright
                        : AppColors.textSecondary,
                    fontSize: 13,
                    fontWeight: unreadCount > 0
                        ? FontWeight.w600
                        : FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: unreadCount > 0
                    ? AppColors.primary.withValues(alpha: 0.14)
                    : AppColors.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: unreadCount > 0
                      ? AppColors.primary.withValues(alpha: 0.35)
                      : AppColors.border,
                ),
              ),
              child: Icon(
                unreadCount > 0
                    ? Icons.notifications_active_rounded
                    : Icons.notifications_none_rounded,
                color: unreadCount > 0
                    ? AppColors.primaryBright
                    : AppColors.textSecondary,
                size: 21,
              ),
            ),
            if (unreadCount > 0)
              Positioned(
                top: -2,
                right: -2,
                child: Container(
                  width: 11,
                  height: 11,
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.background, width: 2),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _AlertsToolbar extends StatelessWidget {
  const _AlertsToolbar({
    required this.unreadOnly,
    required this.unreadCount,
    required this.busy,
    required this.onFilterChanged,
    required this.onMarkAllRead,
  });

  final bool unreadOnly;
  final int unreadCount;
  final bool busy;
  final ValueChanged<bool> onFilterChanged;
  final VoidCallback onMarkAllRead;

  @override
  Widget build(BuildContext context) {
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _FilterChipPill(
              label: 'All',
              selected: !unreadOnly,
              disableAnim: disableAnim,
              onTap: () => onFilterChanged(false),
            ),
            _FilterChipPill(
              label: unreadCount > 0 ? 'Unread ($unreadCount)' : 'Unread',
              selected: unreadOnly,
              disableAnim: disableAnim,
              onTap: () => onFilterChanged(true),
            ),
          ],
        ),
        AnimatedOpacity(
          duration: disableAnim
              ? Duration.zero
              : const Duration(milliseconds: 200),
          opacity: unreadCount > 0 ? 1.0 : 0.0,
          child: IgnorePointer(
            ignoring: unreadCount == 0 || busy,
            child: InkWell(
              onTap: busy ? null : onMarkAllRead,
              borderRadius: BorderRadius.circular(999),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: AppColors.primary.withValues(alpha: 0.3),
                  ),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.done_all_rounded,
                      size: 15,
                      color: AppColors.primaryBright,
                    ),
                    SizedBox(width: 5),
                    Text(
                      'Mark all read',
                      style: TextStyle(
                        color: AppColors.primaryBright,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _FilterChipPill extends StatelessWidget {
  const _FilterChipPill({
    required this.label,
    required this.selected,
    required this.disableAnim,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool disableAnim;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: disableAnim
            ? Duration.zero
            : const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : AppColors.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.border,
          ),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: selected ? AppColors.onPrimary : AppColors.textSecondary,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _AlertCard extends StatefulWidget {
  const _AlertCard({
    super.key,
    required this.item,
    required this.busy,
    required this.disableAnim,
    required this.onTap,
  });

  final AlertItem item;
  final bool busy;
  final bool disableAnim;
  final VoidCallback onTap;

  @override
  State<_AlertCard> createState() => _AlertCardState();
}

class _AlertCardState extends State<_AlertCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final unread = !item.read;
    final meta = _alertVisual(item.type);
    final timeLabel = _formatAlertTime(item.createdAt.toLocal());

    return AnimatedScale(
      scale: _pressed && unread && !widget.busy ? 0.98 : 1.0,
      duration: widget.disableAnim
          ? Duration.zero
          : const Duration(milliseconds: 110),
      curve: Curves.easeOutCubic,
      child: AnimatedContainer(
        duration: widget.disableAnim
            ? Duration.zero
            : const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          color: unread ? const Color(0xFF111A2D) : AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: unread
                ? meta.color.withValues(alpha: 0.4)
                : AppColors.border,
          ),
          boxShadow: unread
              ? [
                  BoxShadow(
                    color: meta.color.withValues(alpha: 0.08),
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
            onTap: unread && !widget.busy ? widget.onTap : null,
            onHighlightChanged: (value) {
              if (_pressed != value) setState(() => _pressed = value);
            },
            splashColor: meta.color.withValues(alpha: 0.12),
            highlightColor: meta.color.withValues(alpha: 0.05),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: meta.color.withValues(
                        alpha: unread ? 0.16 : 0.09,
                      ),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: meta.color.withValues(
                          alpha: unread ? 0.35 : 0.16,
                        ),
                      ),
                    ),
                    child: Icon(
                      meta.icon,
                      size: 20,
                      color: unread
                          ? meta.color
                          : meta.color.withValues(alpha: 0.72),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: meta.color.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                meta.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: unread
                                      ? meta.color
                                      : AppColors.textSecondary,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.2,
                                ),
                              ),
                            ),
                            Text(
                              timeLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          item.message,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: unread
                                ? AppColors.textPrimary
                                : AppColors.textSecondary,
                            fontSize: 14,
                            fontWeight: unread
                                ? FontWeight.w700
                                : FontWeight.w500,
                            height: 1.35,
                          ),
                        ),
                        if (unread) ...[
                          const SizedBox(height: 6),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  color: meta.color,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 5),
                              Flexible(
                                child: Text(
                                  'Tap to mark read',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: meta.color.withValues(alpha: 0.9),
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyAlertsCard extends StatelessWidget {
  const _EmptyAlertsCard({
    required this.filteredUnread,
    required this.onShowAll,
  });

  final bool filteredUnread;
  final VoidCallback onShowAll;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 30),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: filteredUnread
                  ? AppColors.success.withValues(alpha: 0.12)
                  : AppColors.primary.withValues(alpha: 0.12),
              shape: BoxShape.circle,
              border: Border.all(
                color: filteredUnread
                    ? AppColors.success.withValues(alpha: 0.28)
                    : AppColors.primary.withValues(alpha: 0.28),
              ),
            ),
            child: Icon(
              filteredUnread
                  ? Icons.check_circle_outline_rounded
                  : Icons.notifications_none_rounded,
              size: 27,
              color: filteredUnread
                  ? AppColors.success
                  : AppColors.primaryBright,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            filteredUnread ? 'All caught up!' : 'No alerts yet',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 16.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            filteredUnread
                ? 'You have no unread notifications right now.'
                : 'Payment reports, confirmations, and ride updates will appear here.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
              height: 1.4,
            ),
          ),
          if (filteredUnread) ...[
            const SizedBox(height: 14),
            OutlinedButton(
              onPressed: onShowAll,
              child: const Text('View all alerts'),
            ),
          ],
        ],
      ),
    );
  }
}

class _AlertStaggerIn extends StatelessWidget {
  const _AlertStaggerIn({
    super.key,
    required this.index,
    required this.disableAnim,
    required this.child,
  });

  final int index;
  final bool disableAnim;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (disableAnim) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: Duration(milliseconds: 240 + (index * 50)),
      curve: Curves.easeOutCubic,
      builder: (context, t, inner) => Opacity(
        opacity: t.clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(0, (1.0 - t) * 12),
          child: inner,
        ),
      ),
      child: child,
    );
  }
}

class _AlertVisual {
  const _AlertVisual({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;
}

_AlertVisual _alertVisual(String type) => switch (type) {
  'payment_confirmed' => const _AlertVisual(
    icon: Icons.verified_rounded,
    label: 'Confirmed',
    color: AppColors.success,
  ),
  'payment_reported' => const _AlertVisual(
    icon: Icons.receipt_long_rounded,
    label: 'Payment',
    color: AppColors.primaryBright,
  ),
  _ => const _AlertVisual(
    icon: Icons.notifications_rounded,
    label: 'Update',
    color: Color(0xFF60A5FA),
  ),
};

String _formatAlertTime(DateTime localTime) {
  final now = DateTime.now();
  final diff = now.difference(localTime);
  if (diff.inSeconds < 60 && !diff.isNegative) return 'Just now';
  if (diff.inMinutes < 60 && !diff.isNegative) return '${diff.inMinutes}m ago';
  if (diff.inHours < 24 && !diff.isNegative && localTime.day == now.day) {
    return '${diff.inHours}h ago';
  }
  return DateFormat('MMM d · h:mm a').format(localTime);
}
