import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../app/theme/app_theme.dart';

enum RideHistoryPayment { pending, checkout, reported, paid }

class RideHistoryRider {
  const RideHistoryRider({
    required this.id,
    required this.name,
    required this.isPayer,
    required this.status,
  });

  final String id;
  final String name;
  final bool isPayer;
  final RideHistoryPayment status;
}

class RideHistoryEntry {
  const RideHistoryEntry({
    required this.date,
    required this.id,
    required this.isPayer,
    required this.checkedIn,
    required this.payerName,
    required this.expected,
    required this.collected,
    required this.totalFare,
    required this.riderCount,
    required this.payment,
    required this.riders,
  });

  final String date;
  final String? id;
  final bool isPayer;
  final bool checkedIn;
  final String? payerName;
  final int expected;
  final int collected;
  final int totalFare;
  final int riderCount;
  final RideHistoryPayment? payment;
  final List<RideHistoryRider> riders;

  int get outstanding => (expected - collected).clamp(0, expected);
}

class RideHistoryView extends StatelessWidget {
  const RideHistoryView({
    super.key,
    required this.entries,
    required this.today,
    required this.selectedDate,
    required this.busy,
    required this.hasMore,
    this.refreshingDates = const {},
    required this.onPickDate,
    required this.onClearDate,
    required this.onOpenWeeklyPayments,
    required this.onLoadMore,
    required this.onExpandEntry,
  });

  final List<RideHistoryEntry> entries;
  final String today;
  final DateTime? selectedDate;
  final bool busy;
  final bool hasMore;
  final Set<String> refreshingDates;
  final VoidCallback onPickDate;
  final VoidCallback onClearDate;
  final VoidCallback onOpenWeeklyPayments;
  final VoidCallback onLoadMore;
  final ValueChanged<RideHistoryEntry> onExpandEntry;

  @override
  Widget build(BuildContext context) {
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    final totalCollected = entries.fold<int>(
      0,
      (sum, e) => sum + (e.isPayer ? e.collected : 0),
    );
    final totalDue = entries.fold<int>(
      0,
      (sum, e) => sum + (e.isPayer ? e.outstanding : 0),
    );
    final hasPayerEntries = entries.any((e) => e.isPayer);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _HistoryHeader(
          count: entries.length,
          selectedDate: selectedDate,
          hasMore: hasMore,
        ),
        const SizedBox(height: 14),
        _ActionRow(
          selectedDate: selectedDate,
          busy: busy,
          onPickDate: onPickDate,
          onOpenWeeklyPayments: onOpenWeeklyPayments,
        ),
        AnimatedSize(
          duration: disableAnim
              ? Duration.zero
              : const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: selectedDate == null
              ? const SizedBox.shrink()
              : Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: _ActiveDateFilterBanner(
                    date: selectedDate!,
                    busy: busy,
                    onClear: onClearDate,
                  ),
                ),
        ),
        if (entries.isNotEmpty && hasPayerEntries) ...[
          const SizedBox(height: 14),
          _StaggerIn(
            index: 0,
            disableAnim: disableAnim,
            child: _SummaryStrip(
              rideCount: entries.length,
              collected: totalCollected,
              due: totalDue,
              hasMore: hasMore,
            ),
          ),
        ],
        const SizedBox(height: 16),
        if (entries.isEmpty)
          _StaggerIn(
            index: 1,
            disableAnim: disableAnim,
            child: _EmptyHistoryCard(
              filtered: selectedDate != null,
              busy: busy,
              onClearDate: onClearDate,
            ),
          )
        else
          for (var i = 0; i < entries.length; i++) ...[
            _StaggerIn(
              key: ValueKey('ride-history-stagger-${entries[i].date}'),
              index: (i + 1).clamp(0, 6),
              disableAnim: disableAnim,
              child: _RideDayCard(
                key: ValueKey('ride-history-card-${entries[i].date}'),
                entry: entries[i],
                today: today,
                disableAnim: disableAnim,
                refreshing: refreshingDates.contains(entries[i].date),
                onExpand: () => onExpandEntry(entries[i]),
              ),
            ),
            if (i < entries.length - 1) const SizedBox(height: 12),
          ],
        if (hasMore) ...[
          const SizedBox(height: 16),
          _LoadMoreButton(busy: busy, onPressed: onLoadMore),
        ],
        const SizedBox(height: 8),
      ],
    );
  }
}

class _HistoryHeader extends StatelessWidget {
  const _HistoryHeader({
    required this.count,
    required this.selectedDate,
    required this.hasMore,
  });

  final int count;
  final DateTime? selectedDate;
  final bool hasMore;

  @override
  Widget build(BuildContext context) {
    final subtitle = selectedDate != null
        ? 'Filtered to ${DateFormat('EEE, MMM d, yyyy').format(selectedDate!)}'
        : count == 0
        ? 'Your daily fares & payment records'
        : '$count ${count == 1 ? 'ride' : 'rides'}${hasMore ? '+' : ''} recorded';

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Ride history',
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
                duration: MediaQuery.disableAnimationsOf(context)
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
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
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
              color: AppColors.primary.withValues(alpha: 0.28),
            ),
          ),
          child: const Icon(
            Icons.history_rounded,
            color: AppColors.primaryBright,
            size: 21,
          ),
        ),
      ],
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.selectedDate,
    required this.busy,
    required this.onPickDate,
    required this.onOpenWeeklyPayments,
  });

  final DateTime? selectedDate;
  final bool busy;
  final VoidCallback onPickDate;
  final VoidCallback onOpenWeeklyPayments;

  @override
  Widget build(BuildContext context) {
    final isFiltered = selectedDate != null;
    final dateLabel = isFiltered
        ? DateFormat('MMM d, yyyy').format(selectedDate!)
        : 'Choose date';

    return Row(
      children: [
        Expanded(
          child: _ActionTile(
            icon: Icons.calendar_month_rounded,
            label: dateLabel,
            sublabel: isFiltered ? 'Date filtered' : 'Filter rides',
            accentColor: AppColors.primary,
            highlighted: isFiltered,
            enabled: !busy,
            onTap: onPickDate,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _ActionTile(
            icon: Icons.payments_rounded,
            label: 'Weekly pay',
            sublabel: 'View dues',
            accentColor: AppColors.success,
            highlighted: false,
            enabled: !busy,
            onTap: onOpenWeeklyPayments,
          ),
        ),
      ],
    );
  }
}

class _ActionTile extends StatefulWidget {
  const _ActionTile({
    required this.icon,
    required this.label,
    required this.sublabel,
    required this.accentColor,
    required this.highlighted,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String sublabel;
  final Color accentColor;
  final bool highlighted;
  final bool enabled;
  final VoidCallback onTap;

  @override
  State<_ActionTile> createState() => _ActionTileState();
}

class _ActionTileState extends State<_ActionTile> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    final borderColor = widget.highlighted
        ? widget.accentColor.withValues(alpha: 0.65)
        : AppColors.border;
    final bgColor = widget.highlighted
        ? widget.accentColor.withValues(alpha: 0.1)
        : AppColors.surface;

    return AnimatedScale(
      scale: _pressed && widget.enabled ? 0.96 : 1.0,
      duration: disableAnim ? Duration.zero : const Duration(milliseconds: 110),
      curve: Curves.easeOutCubic,
      child: Material(
        color: bgColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: borderColor),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.enabled ? widget.onTap : null,
          onHighlightChanged: (value) {
            if (_pressed != value) setState(() => _pressed = value);
          },
          splashColor: widget.accentColor.withValues(alpha: 0.14),
          highlightColor: widget.accentColor.withValues(alpha: 0.06),
          child: Opacity(
            opacity: widget.enabled ? 1.0 : 0.55,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: widget.accentColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      widget.icon,
                      size: 18,
                      color: widget.accentColor,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          widget.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            height: 1.15,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          widget.sublabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            height: 1.15,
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
      ),
    );
  }
}

class _ActiveDateFilterBanner extends StatelessWidget {
  const _ActiveDateFilterBanner({
    required this.date,
    required this.busy,
    required this.onClear,
  });

  final DateTime date;
  final bool busy;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.filter_alt_rounded,
            size: 16,
            color: AppColors.primaryBright,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              DateFormat('MMM d, yyyy').format(date),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 8),
          InkWell(
            onTap: busy ? null : onClear,
            borderRadius: BorderRadius.circular(8),
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Show all',
                    style: TextStyle(
                      color: AppColors.primaryBright,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  SizedBox(width: 2),
                  Icon(
                    Icons.close_rounded,
                    size: 14,
                    color: AppColors.primaryBright,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryStrip extends StatelessWidget {
  const _SummaryStrip({
    required this.rideCount,
    required this.collected,
    required this.due,
    required this.hasMore,
  });

  final int rideCount;
  final int collected;
  final int due;
  final bool hasMore;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF10192B), Color(0xFF0D1422)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: _SummaryStat(
              label: hasMore ? 'Loaded' : 'Rides',
              value: '$rideCount',
              color: AppColors.textPrimary,
            ),
          ),
          const _VerticalHairline(),
          Expanded(
            child: _SummaryStat(
              label: 'Collected',
              value: '₹$collected',
              color: AppColors.success,
            ),
          ),
          const _VerticalHairline(),
          Expanded(
            child: _SummaryStat(
              label: 'Still due',
              value: due == 0 ? '₹0' : '₹$due',
              color: due == 0 ? AppColors.textSecondary : AppColors.danger,
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryStat extends StatelessWidget {
  const _SummaryStat({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: AnimatedSwitcher(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 220),
              child: Text(
                value,
                key: ValueKey(value),
                maxLines: 1,
                style: TextStyle(
                  color: color,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.2,
                ),
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _VerticalHairline extends StatelessWidget {
  const _VerticalHairline();

  @override
  Widget build(BuildContext context) {
    return Container(width: 1, height: 30, color: AppColors.border);
  }
}

class _RideDayCard extends StatefulWidget {
  const _RideDayCard({
    super.key,
    required this.entry,
    required this.today,
    required this.disableAnim,
    required this.refreshing,
    required this.onExpand,
  });

  final RideHistoryEntry entry;
  final String today;
  final bool disableAnim;
  final bool refreshing;
  final VoidCallback onExpand;

  @override
  State<_RideDayCard> createState() => _RideDayCardState();
}

class _RideDayCardState extends State<_RideDayCard> {
  bool _expanded = false;
  bool _pressed = false;

  @override
  void initState() {
    super.initState();
    final stored = PageStorage.maybeOf(context)?.readState(
      context,
      identifier: ('ride-history-open', widget.entry.date),
    );
    if (stored is bool) _expanded = stored;
  }

  void _toggle() {
    final next = !_expanded;
    setState(() => _expanded = next);
    PageStorage.maybeOf(context)?.writeState(
      context,
      next,
      identifier: ('ride-history-open', widget.entry.date),
    );
    if (next) widget.onExpand();
  }

  @override
  Widget build(BuildContext context) {
    final entry = widget.entry;
    final parsed = DateTime.parse(entry.date);
    final isToday = entry.date == widget.today;
    final isYesterday =
        entry.date ==
        DateFormat(
          'yyyy-MM-dd',
        ).format(DateTime.parse(widget.today).subtract(const Duration(days: 1)));

    if (!entry.isPayer) {
      return _NonPayerRideCard(
        entry: entry,
        parsedDate: parsed,
        isToday: isToday,
        isYesterday: isYesterday,
      );
    }

    final outstanding = entry.outstanding;
    final isSettled = entry.expected > 0 && outstanding == 0;
    final hasDue = outstanding > 0;
    final progress = entry.expected <= 0
        ? (entry.riderCount > 0 ? 1.0 : 0.0)
        : (entry.collected / entry.expected).clamp(0.0, 1.0);

    final accentColor = hasDue
        ? AppColors.primary
        : isSettled
        ? AppColors.success
        : AppColors.textSecondary;

    final borderColor = _expanded
        ? AppColors.primary.withValues(alpha: 0.45)
        : AppColors.border;

    return AnimatedScale(
      scale: _pressed ? 0.985 : 1.0,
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
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: borderColor),
          boxShadow: _expanded
              ? [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.08),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  ),
                ]
              : const [],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: _toggle,
                onHighlightChanged: (value) {
                  if (_pressed != value) setState(() => _pressed = value);
                },
                splashColor: AppColors.primary.withValues(alpha: 0.1),
                highlightColor: AppColors.primary.withValues(alpha: 0.04),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 14, 12, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          _DateTile(date: parsed, accentColor: accentColor),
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
                                    Text(
                                      DateFormat('EEE, MMM d, yyyy')
                                          .format(parsed),
                                      style: const TextStyle(
                                        color: AppColors.textPrimary,
                                        fontSize: 15.5,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: -0.2,
                                        height: 1.2,
                                      ),
                                    ),
                                    if (isToday || isYesterday)
                                      _TinyTag(
                                        label: isToday ? 'TODAY' : 'YESTERDAY',
                                        color: isToday
                                            ? AppColors.primaryBright
                                            : AppColors.textSecondary,
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${entry.riderCount} ${entry.riderCount == 1 ? 'rider' : 'riders'} · ₹${entry.totalFare} total fare',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AppColors.textSecondary,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: AppColors.surfaceAlt,
                              shape: BoxShape.circle,
                              border: Border.all(color: AppColors.border),
                            ),
                            child: AnimatedRotation(
                              turns: _expanded ? 0.5 : 0.0,
                              duration: widget.disableAnim
                                  ? Duration.zero
                                  : const Duration(milliseconds: 240),
                              curve: Curves.easeOutCubic,
                              child: const Icon(
                                Icons.keyboard_arrow_down_rounded,
                                color: AppColors.textPrimary,
                                size: 20,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 11),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          _StatusPill(
                            icon: Icons.check_circle_rounded,
                            label: '₹${entry.collected} collected',
                            color: entry.collected > 0
                                ? AppColors.success
                                : AppColors.textSecondary,
                            bgColor: entry.collected > 0
                                ? AppColors.successBg
                                : AppColors.surfaceAlt,
                          ),
                          if (hasDue)
                            _StatusPill(
                              icon: Icons.schedule_rounded,
                              label: '₹$outstanding due',
                              color: AppColors.danger,
                              bgColor: AppColors.dangerBg,
                            )
                          else if (isSettled)
                            const _StatusPill(
                              icon: Icons.verified_rounded,
                              label: 'All settled',
                              color: AppColors.success,
                              bgColor: AppColors.successBg,
                            )
                          else
                            const _StatusPill(
                              icon: Icons.person_outline_rounded,
                              label: 'No dues',
                              color: AppColors.textSecondary,
                              bgColor: AppColors.surfaceAlt,
                            ),
                        ],
                      ),
                      const SizedBox(height: 11),
                      _CollectionProgressBar(
                        progress: progress,
                        color: hasDue ? AppColors.primary : AppColors.success,
                        disableAnim: widget.disableAnim,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            AnimatedSize(
              duration: widget.disableAnim
                  ? Duration.zero
                  : const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: !_expanded
                  ? const SizedBox.shrink()
                  : _ExpandedRosterSection(
                      riders: entry.riders,
                      refreshing: widget.refreshing,
                      disableAnim: widget.disableAnim,
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NonPayerRideCard extends StatelessWidget {
  const _NonPayerRideCard({
    required this.entry,
    required this.parsedDate,
    required this.isToday,
    required this.isYesterday,
  });

  final RideHistoryEntry entry;
  final DateTime parsedDate;
  final bool isToday;
  final bool isYesterday;

  @override
  Widget build(BuildContext context) {
    final status = entry.payment ?? RideHistoryPayment.pending;
    final style = _paymentPillStyle(status, isPayer: false);
    final payerText = entry.payerName == null
        ? 'You checked in · Payer not assigned'
        : 'You checked in · Payee: ${entry.payerName}';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          _DateTile(date: parsedDate, accentColor: style.color),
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
                    Text(
                      DateFormat('EEE, MMM d, yyyy').format(parsedDate),
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.2,
                      ),
                    ),
                    if (isToday || isYesterday)
                      _TinyTag(
                        label: isToday ? 'TODAY' : 'YESTERDAY',
                        color: isToday
                            ? AppColors.primaryBright
                            : AppColors.textSecondary,
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  payerText,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 8),
                _StatusPill(
                  icon: style.icon,
                  label: style.label,
                  color: style.color,
                  bgColor: style.bgColor,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DateTile extends StatelessWidget {
  const _DateTile({required this.date, required this.accentColor});

  final DateTime date;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 52,
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: accentColor.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accentColor.withValues(alpha: 0.28)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            DateFormat('MMM').format(date).toUpperCase(),
            maxLines: 1,
            style: TextStyle(
              color: accentColor,
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 1),
          Text(
            DateFormat('d').format(date),
            maxLines: 1,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 20,
              fontWeight: FontWeight.w800,
              height: 1.15,
            ),
          ),
        ],
      ),
    );
  }
}

class _CollectionProgressBar extends StatelessWidget {
  const _CollectionProgressBar({
    required this.progress,
    required this.color,
    required this.disableAnim,
  });

  final double progress;
  final Color color;
  final bool disableAnim;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: SizedBox(
        height: 4.5,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: progress),
          duration: disableAnim
              ? Duration.zero
              : const Duration(milliseconds: 520),
          curve: Curves.easeOutCubic,
          builder: (context, value, _) {
            return LinearProgressIndicator(
              value: value,
              backgroundColor: AppColors.surfaceAlt,
              valueColor: AlwaysStoppedAnimation<Color>(color),
              minHeight: 4.5,
            );
          },
        ),
      ),
    );
  }
}

class _ExpandedRosterSection extends StatelessWidget {
  const _ExpandedRosterSection({
    required this.riders,
    required this.refreshing,
    required this.disableAnim,
  });

  final List<RideHistoryRider> riders;
  final bool refreshing;
  final bool disableAnim;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFF0A101D),
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Who came and paid',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              if (refreshing) ...[
                const SizedBox(
                  width: 12,
                  height: 12,
                  child: CircularProgressIndicator(
                    strokeWidth: 1.8,
                    color: AppColors.primaryBright,
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.surfaceAlt,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: AppColors.border),
                ),
                child: Text(
                  '${riders.length}',
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (riders.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 6),
              child: Text(
                'No riders recorded for this day.',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
              ),
            )
          else
            for (var i = 0; i < riders.length; i++) ...[
              _RosterRow(rider: riders[i]),
              if (i < riders.length - 1) const SizedBox(height: 8),
            ],
        ],
      ),
    );
  }
}

class _RosterRow extends StatelessWidget {
  const _RosterRow({required this.rider});

  final RideHistoryRider rider;

  @override
  Widget build(BuildContext context) {
    final style = _paymentPillStyle(rider.status, isPayer: rider.isPayer);
    final initial = rider.name.trim().isEmpty
        ? '?'
        : rider.name.trim()[0].toUpperCase();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.75)),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: style.color.withValues(alpha: 0.14),
              shape: BoxShape.circle,
              border: Border.all(color: style.color.withValues(alpha: 0.35)),
            ),
            child: Text(
              initial,
              style: TextStyle(
                color: style.color,
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  rider.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    height: 1.15,
                  ),
                ),
                const SizedBox(height: 1),
                const Text(
                  'Came that day',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 138),
            child: _StatusPill(
              icon: style.icon,
              label: style.shortLabel,
              color: style.color,
              bgColor: style.bgColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({
    required this.icon,
    required this.label,
    required this.color,
    required this.bgColor,
  });

  final IconData icon;
  final String label;
  final Color color;
  final Color bgColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4.5),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12.5, color: color),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: color,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                height: 1.1,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TinyTag extends StatelessWidget {
  const _TinyTag({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        maxLines: 1,
        style: TextStyle(
          color: color,
          fontSize: 9.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.4,
          height: 1.1,
        ),
      ),
    );
  }
}

class _EmptyHistoryCard extends StatelessWidget {
  const _EmptyHistoryCard({
    required this.filtered,
    required this.busy,
    required this.onClearDate,
  });

  final bool filtered;
  final bool busy;
  final VoidCallback onClearDate;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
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
              color: AppColors.primary.withValues(alpha: 0.12),
              shape: BoxShape.circle,
              border: Border.all(
                color: AppColors.primary.withValues(alpha: 0.25),
              ),
            ),
            child: Icon(
              filtered
                  ? Icons.event_busy_rounded
                  : Icons.directions_bus_outlined,
              size: 26,
              color: AppColors.primaryBright,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            filtered ? 'No ride on this date' : 'No saved rides yet',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 16.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            filtered
                ? 'Try picking another date or browse all your saved rides.'
                : 'Your daily rides and payment records will appear here after you check in.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
              height: 1.4,
            ),
          ),
          if (filtered) ...[
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: busy ? null : onClearDate,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Show all dates'),
            ),
          ],
        ],
      ),
    );
  }
}

class _LoadMoreButton extends StatelessWidget {
  const _LoadMoreButton({required this.busy, required this.onPressed});

  final bool busy;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: busy ? null : onPressed,
      icon: busy
          ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.expand_more_rounded, size: 20),
      label: Text(busy ? 'Loading…' : 'Load older rides'),
    );
  }
}

class _StaggerIn extends StatelessWidget {
  const _StaggerIn({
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
    return child;
  }
}

class _PillStyle {
  const _PillStyle({
    required this.icon,
    required this.label,
    required this.shortLabel,
    required this.color,
    required this.bgColor,
  });

  final IconData icon;
  final String label;
  final String shortLabel;
  final Color color;
  final Color bgColor;
}

_PillStyle _paymentPillStyle(
  RideHistoryPayment status, {
  required bool isPayer,
}) {
  if (isPayer) {
    return _PillStyle(
      icon: Icons.star_rounded,
      label: 'Payer',
      shortLabel: 'Payer',
      color: AppColors.primaryBright,
      bgColor: AppColors.primary.withValues(alpha: 0.14),
    );
  }
  return switch (status) {
    RideHistoryPayment.paid => const _PillStyle(
      icon: Icons.check_circle_rounded,
      label: 'Paid · ₹20',
      shortLabel: 'Paid · ₹20',
      color: AppColors.success,
      bgColor: AppColors.successBg,
    ),
    RideHistoryPayment.reported => _PillStyle(
      icon: Icons.hourglass_top_rounded,
      label: 'Awaiting confirmation',
      shortLabel: 'Awaiting',
      color: AppColors.primaryBright,
      bgColor: AppColors.primary.withValues(alpha: 0.14),
    ),
    RideHistoryPayment.checkout => _PillStyle(
      icon: Icons.sync_rounded,
      label: 'Checkout in progress',
      shortLabel: 'Checkout',
      color: const Color(0xFF60A5FA),
      bgColor: const Color(0xFF132238),
    ),
    RideHistoryPayment.pending => const _PillStyle(
      icon: Icons.schedule_rounded,
      label: '₹20 pending',
      shortLabel: 'Due · ₹20',
      color: AppColors.danger,
      bgColor: AppColors.dangerBg,
    ),
  };
}
