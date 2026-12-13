import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../design/app_design.dart';
import '../../../design/buyer_icons.dart';
import '../../../design/design_widgets.dart';
import '../application/preorder_provider.dart';
import '../domain/preorder.dart';
import 'checkout_widgets.dart';

Future<PreorderSlot?> choosePreorderSlot(
  BuildContext context, {
  required String kitchenId,
  required int total,
  DateTime? selectedStart,
  DateTime? selectedEnd,
}) => showModalBottomSheet<PreorderSlot>(
  context: context,
  useRootNavigator: true,
  useSafeArea: true,
  isScrollControlled: true,
  showDragHandle: true,
  backgroundColor: AppDesign.canvas,
  constraints: const BoxConstraints(maxWidth: AppDesign.maxContentWidth),
  builder: (context) => SizedBox(
    height: math.min(650, MediaQuery.sizeOf(context).height * .92),
    child: _PreorderSheet(
      kitchenId: kitchenId,
      total: total,
      selectedStart: selectedStart,
      selectedEnd: selectedEnd,
    ),
  ),
);

class _PreorderSheet extends ConsumerStatefulWidget {
  const _PreorderSheet({
    required this.kitchenId,
    required this.total,
    this.selectedStart,
    this.selectedEnd,
  });

  final String kitchenId;
  final int total;
  final DateTime? selectedStart;
  final DateTime? selectedEnd;

  @override
  ConsumerState<_PreorderSheet> createState() => _PreorderSheetState();
}

class _PreorderSheetState extends ConsumerState<_PreorderSheet> {
  DateTime? _day;
  DateTime? _start;
  bool _changedDay = false;

  @override
  Widget build(BuildContext context) {
    final provider = preorderAvailabilityProvider(widget.kitchenId);
    final result = ref.watch(provider);
    final availability = result.asData?.value;
    final days = availability?.days ?? const <PreorderDay>[];
    final now = DateTime.now();
    final requestedDay = _day ?? widget.selectedStart;
    final day =
        days
            .where((entry) => DateUtils.isSameDay(entry.date, requestedDay))
            .firstOrNull ??
        days.where((entry) => entry.hasAvailability(now)).firstOrNull ??
        days.firstOrNull;
    final start = _changedDay ? _start : widget.selectedStart;
    final selected = day?.slots
        .where(
          (slot) =>
              slot.start == start &&
              (_changedDay ||
                  widget.selectedEnd?.isAtSameMomentAs(slot.end) != false) &&
              slot.canBookAt(now),
        )
        .firstOrNull;
    final lastWindowEnd =
        availability?.lastWindowEnd ??
        day?.slots
            .where((slot) => slot.status != PreorderSlotStatus.closed)
            .lastOrNull
            ?.end;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Row(
            spacing: 10,
            children: [
              const CircleAvatar(
                backgroundColor: AppDesign.softGreen,
                child: BuyerGlyphIcon(BuyerGlyph.clock, color: AppDesign.brand),
              ),
              const Expanded(
                child: Text(
                  'تحديد موعد الطلب المسبق',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                ),
              ),
              IconButton.filled(
                tooltip: 'إغلاق',
                style: IconButton.styleFrom(backgroundColor: AppDesign.card),
                onPressed: () => Navigator.pop(context),
                icon: const BuyerGlyphIcon(
                  BuyerGlyph.close,
                  color: AppDesign.mutedInk,
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 1, color: AppDesign.outline),
        Expanded(
          child: result.isLoading
              ? const Center(child: CircularProgressIndicator())
              : result.hasError
              ? Center(
                  child: TextButton.icon(
                    onPressed: () => ref.invalidate(provider),
                    icon: const BuyerGlyphIcon(BuyerGlyph.refresh),
                    label: const Text('تعذّر تحميل المواعيد. جرّب مرة تانية'),
                  ),
                )
              : day == null
              ? const Center(child: Text('ما في مواعيد متاحة حالياً.'))
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
                  children: [
                    const _SectionTitle(
                      BuyerGlyph.calendar,
                      'اختار يوم التوصيل',
                    ),
                    const SizedBox(height: 8),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        spacing: 8,
                        children: [
                          for (final option in days)
                            _DayButton(
                              day: option,
                              selected: option == day,
                              available: option.hasAvailability(now),
                              onTap: () => setState(() {
                                _day = option.date;
                                _start = null;
                                _changedDay = true;
                              }),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    _SectionTitle(
                      BuyerGlyph.clock,
                      'الأوقات المتاحة للتوصيل',
                      detail: _dayLabel(context, day.date),
                    ),
                    const SizedBox(height: 9),
                    if (day.slots.isEmpty)
                      const Text('ما في مواعيد توصيل بهاليوم.'),
                    LayoutBuilder(
                      builder: (context, constraints) => Wrap(
                        spacing: 9,
                        runSpacing: 9,
                        children: [
                          for (final slot in day.slots)
                            SizedBox(
                              width:
                                  constraints.maxWidth < 280 ||
                                      slot.status == PreorderSlotStatus.closed
                                  ? constraints.maxWidth
                                  : (constraints.maxWidth - 9) / 2,
                              child: _TimeButton(
                                slot: slot,
                                selected: selected == slot,
                                available: slot.canBookAt(now),
                                onTap: () => setState(() {
                                  _day = day.date;
                                  _start = slot.start;
                                  _changedDay = true;
                                }),
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (lastWindowEnd case final endsAt?) ...[
                      const SizedBox(height: 16),
                      DesignSurface(
                        border: AppDesign.preorder.withValues(alpha: .42),
                        color: AppDesign.softAmber,
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            spacing: 8,
                            children: [
                              const BuyerGlyphIcon(
                                BuyerGlyph.information,
                                size: 19,
                                color: AppDesign.featured,
                              ),
                              Expanded(
                                child: Text(
                                  'آخر وقت للتوصيل المسبق الساعة ${orderTime(context, endsAt)}',
                                  style: const TextStyle(
                                    color: AppDesign.preorderInk,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
        ),
        ColoredBox(
          color: AppDesign.card,
          child: SafeArea(
            top: false,
            minimum: const EdgeInsets.fromLTRB(16, 12, 16, 14),
            child: FilledButton(
              onPressed: selected == null
                  ? null
                  : () {
                      if (selected.canBookAt(DateTime.now())) {
                        Navigator.pop(context, selected);
                      } else {
                        setState(() => _start = null);
                      }
                    },
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(53),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                backgroundColor: AppDesign.brand,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(15),
                ),
              ),
              child: Row(
                spacing: 8,
                children: [
                  const BuyerGlyphIcon(BuyerGlyph.verified, size: 20),
                  const Expanded(
                    child: Text(
                      'تأكيد الموعد والمتابعة',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                  Text(
                    orderMoney(widget.total),
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

String _dayLabel(BuildContext context, DateTime date) {
  const weekdays = [
    'الاثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
    'السبت',
    'الأحد',
  ];
  final monthDay = MaterialLocalizations.of(context).formatShortMonthDay(date);
  return '${weekdays[date.weekday - 1]} $monthDay';
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.glyph, this.title, {this.detail});

  final BuyerGlyph glyph;
  final String title;
  final String? detail;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 7,
    children: [
      BuyerGlyphIcon(glyph, color: AppDesign.brand, size: 19),
      Expanded(
        flex: 4,
        child: Text(
          title,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
      ),
      if (detail case final text?)
        Flexible(
          flex: 2,
          child: Text(
            text,
            style: const TextStyle(fontSize: 12, color: AppDesign.mutedInk),
          ),
        ),
    ],
  );
}

class _DayButton extends StatelessWidget {
  const _DayButton({
    required this.day,
    required this.available,
    required this.selected,
    required this.onTap,
  });

  final PreorderDay day;
  final bool available;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final relative = DateUtils.isSameDay(day.date, today)
        ? 'اليوم'
        : DateUtils.isSameDay(day.date, DateUtils.addDaysToDate(today, 1))
        ? 'بكرا'
        : null;
    final date = _dayLabel(context, day.date);
    final color = selected ? Colors.white : AppDesign.ink;
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? AppDesign.brand : AppDesign.card,
        shape: RoundedRectangleBorder(
          side: BorderSide(
            color: selected ? AppDesign.brand : AppDesign.outline,
          ),
          borderRadius: BorderRadius.circular(15),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(15),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 102, maxWidth: 107),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    relative ?? date,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: color,
                    ),
                  ),
                  Text(
                    !available
                        ? 'غير متاح'
                        : relative == null
                        ? 'متاح'
                        : date,
                    style: TextStyle(
                      fontSize: 12,
                      color: selected ? Colors.white : AppDesign.mutedInk,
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

class _TimeButton extends StatelessWidget {
  const _TimeButton({
    required this.slot,
    required this.available,
    required this.selected,
    required this.onTap,
  });

  final PreorderSlot slot;
  final bool available;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final full = slot.status == PreorderSlotStatus.full;
    final label = selected
        ? 'تم اختياره'
        : available
        ? 'متاح'
        : full
        ? 'ممتلئ'
        : 'غير متاح';
    final color = full
        ? AppDesign.danger
        : available
        ? AppDesign.brand
        : AppDesign.mutedInk;
    final radius = BorderRadius.circular(15);
    return Semantics(
      button: true,
      enabled: available,
      selected: selected,
      child: Material(
        color: selected
            ? AppDesign.softGreen
            : available
            ? AppDesign.card
            : AppDesign.selectedSurface,
        shape: RoundedRectangleBorder(
          side: BorderSide(
            color: selected ? AppDesign.brand : AppDesign.outline,
            width: selected ? 2 : 1,
          ),
          borderRadius: radius,
        ),
        child: InkWell(
          onTap: available ? onTap : null,
          borderRadius: radius,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
            child: Row(
              spacing: 6,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${orderTime(context, slot.start)} – ${orderTime(context, slot.end)}',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: available ? AppDesign.ink : AppDesign.mutedInk,
                          decoration: available
                              ? null
                              : TextDecoration.lineThrough,
                        ),
                      ),
                      Text(
                        label,
                        style: TextStyle(
                          fontSize: 12,
                          color: color,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                if (selected || full)
                  BuyerGlyphIcon(
                    selected ? BuyerGlyph.verified : BuyerGlyph.close,
                    size: 21,
                    color: color,
                  )
                else if (available)
                  Container(
                    width: 15,
                    height: 15,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: AppDesign.mutedInk),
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
