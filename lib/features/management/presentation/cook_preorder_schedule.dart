import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/backend_api.dart';
import '../../../design/app_design.dart';
import '../../../design/buyer_icons.dart';
import '../../checkout/application/orders_provider.dart';
import '../../checkout/application/preorder_provider.dart';
import '../../checkout/domain/preorder.dart';
import '../../checkout/presentation/checkout_widgets.dart';
import '../../kitchen/application/kitchen_providers.dart';
import 'dashboard_widgets.dart';

final _cookWindowsProvider = FutureProvider.autoDispose
    .family<List<PreorderWindowUsage>, String>(
      (ref, kitchenId) =>
          ref.watch(previewOrdersRepositoryProvider).upcomingWindows(kitchenId),
      retry: (_, _) => null,
    );

class CookPreorderSchedule extends ConsumerStatefulWidget {
  const CookPreorderSchedule(this.kitchenId, {super.key});
  final String kitchenId;

  @override
  ConsumerState<CookPreorderSchedule> createState() =>
      _CookPreorderScheduleState();
}

class _CookPreorderScheduleState extends ConsumerState<CookPreorderSchedule> {
  bool _busy = false;

  void _refresh() {
    ref.invalidate(_cookWindowsProvider(widget.kitchenId));
    ref.invalidate(preorderAvailabilityProvider(widget.kitchenId));
    ref.invalidate(kitchenDetailsProvider(widget.kitchenId));
    ref.invalidate(kitchenCatalogProvider);
  }

  Future<void> _edit([PreorderWindowUsage? usage]) async {
    final repository = ref.read(previewOrdersRepositoryProvider);
    final saved = await showCheckoutSheet<bool>(
      context,
      title: usage == null ? 'إضافة موعد' : 'تعديل الموعد',
      child: _WindowForm(
        usage: usage,
        onSave: (window) => repository.saveWindow(
          widget.kitchenId,
          window,
          previousStart: usage?.window.start,
        ),
      ),
    );
    if (mounted && saved == true) _refresh();
  }

  Future<void> _delete(PreorderWindow window) async {
    final confirmed = await confirmCheckoutAction(
      context,
      title: 'حذف الموعد',
      message: 'بدك تحذف هالموعد من الأوقات المعروضة للزبون؟',
      confirmLabel: 'حذف الموعد',
      backLabel: 'رجوع',
      actionColor: AppDesign.danger,
    );
    if (!mounted || !confirmed || _busy) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(previewOrdersRepositoryProvider)
          .deleteWindow(widget.kitchenId, window.start);
    } on Exception catch (error) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(apiMessage(error))));
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        _refresh();
      }
    }
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      const DashboardIntro(
        title: 'مواعيد الطلب المسبق',
        detail: 'حدّد اليوم والوقت وعدد الطلبات اللي فيك تستقبلها بكل موعد.',
        glyph: BuyerGlyph.calendar,
      ),
      const SizedBox(height: 12),
      FilledButton.icon(
        onPressed: _busy ? null : _edit,
        icon: const BuyerGlyphIcon(BuyerGlyph.plus),
        label: const Text('إضافة موعد'),
      ),
      const SizedBox(height: 12),
      ref
          .watch(_cookWindowsProvider(widget.kitchenId))
          .when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, _) =>
                TextButton(onPressed: _refresh, child: Text(apiMessage(error))),
            data: (windows) => Column(
              spacing: 10,
              children: [
                if (windows.isEmpty)
                  const DashboardCard(
                    title: 'لسه ما أضفت مواعيد',
                    subtitle: 'لما تضيف موعد، الزبون بيقدر يختاره من السلّة.',
                  ),
                for (final usage in windows)
                  DashboardCard(
                    title: orderWindow(
                      context,
                      usage.window.start,
                      usage.window.end,
                    ),
                    status: !usage.window.enabled
                        ? 'متوقف'
                        : usage.booked >= usage.window.capacity
                        ? 'ممتلئ'
                        : 'متاح',
                    subtitle:
                        'محجوز ${usage.booked} من ${usage.window.capacity}',
                    children: [
                      Wrap(
                        spacing: 8,
                        children: [
                          TextButton(
                            onPressed: _busy ? null : () => _edit(usage),
                            child: const Text('تعديل الموعد'),
                          ),
                          if (usage.booked == 0)
                            TextButton(
                              onPressed: _busy
                                  ? null
                                  : () => _delete(usage.window),
                              style: TextButton.styleFrom(
                                foregroundColor: AppDesign.danger,
                              ),
                              child: const Text('حذف الموعد'),
                            ),
                        ],
                      ),
                    ],
                  ),
              ],
            ),
          ),
    ],
  );
}

class _WindowForm extends StatefulWidget {
  const _WindowForm({required this.usage, required this.onSave});
  final PreorderWindowUsage? usage;
  final Future<void> Function(PreorderWindow) onSave;

  @override
  State<_WindowForm> createState() => _WindowFormState();
}

class _WindowFormState extends State<_WindowForm> {
  PreorderWindow? get _window => widget.usage?.window;
  bool get _hasBookings => (widget.usage?.booked ?? 0) > 0;
  late DateTime _date = DateUtils.dateOnly(
    _window?.start ?? DateTime.now().add(const Duration(hours: 1)),
  );
  late TimeOfDay? _start = _window == null
      ? null
      : TimeOfDay.fromDateTime(_window!.start);
  late TimeOfDay? _end = _window == null
      ? null
      : TimeOfDay.fromDateTime(_window!.end);
  late bool _enabled = _window?.enabled ?? true;
  late final _capacity = TextEditingController(
    text: (_window?.capacity ?? 1).toString(),
  );
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _capacity.dispose();
    super.dispose();
  }

  Future<void> _pickDay() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final day = await showDatePicker(
      context: context,
      initialDate: _date.isBefore(today) ? today : _date,
      firstDate: today,
      lastDate: DateTime(today.year + 10, 12, 31),
      helpText: 'اختار يوم التوصيل',
    );
    if (mounted && day != null) setState(() => _date = day);
  }

  Future<void> _pickTime({required bool start}) async {
    final time = await showTimePicker(
      context: context,
      initialTime: (start ? _start : _end ?? _start) ?? TimeOfDay.now(),
      helpText: start ? 'وقت البداية' : 'وقت النهاية',
    );
    if (!mounted || time == null) return;
    setState(() {
      if (start) {
        _start = time;
      } else {
        _end = time;
      }
    });
  }

  DateTime _onDate(TimeOfDay time) =>
      DateTime(_date.year, _date.month, _date.day, time.hour, time.minute);

  Future<void> _save() async {
    final start = _start;
    final end = _end;
    final capacity = int.tryParse(_capacity.text.trim());
    if (start == null || end == null || capacity == null || capacity < 1) {
      setState(() => _error = 'حدّد البداية والنهاية وأدخل عدد الطلبات.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onSave(
        PreorderWindow(
          start: _onDate(start),
          end: _onDate(end),
          capacity: capacity,
          enabled: _enabled,
        ),
      );
      if (mounted) Navigator.pop(context, true);
    } on Exception catch (error) {
      if (mounted) setState(() => _error = apiMessage(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 10,
    children: [
      OutlinedButton.icon(
        onPressed: _saving || _hasBookings ? null : _pickDay,
        icon: const BuyerGlyphIcon(BuyerGlyph.calendar, size: 18),
        label: Text(MaterialLocalizations.of(context).formatFullDate(_date)),
      ),
      OutlinedButton(
        onPressed: _saving || _hasBookings
            ? null
            : () => _pickTime(start: true),
        child: Text(
          'وقت البداية${_start == null ? '' : ' · ${_start!.format(context)}'}',
        ),
      ),
      OutlinedButton(
        onPressed: _saving || _hasBookings
            ? null
            : () => _pickTime(start: false),
        child: Text(
          'وقت النهاية${_end == null ? '' : ' · ${_end!.format(context)}'}',
        ),
      ),
      if (_hasBookings)
        const Text('في طلبات مرتبطة بهالموعد. فيك توقف الحجوزات الجديدة.'),
      TextField(
        controller: _capacity,
        enabled: !_saving,
        keyboardType: TextInputType.number,
        decoration: const InputDecoration(labelText: 'عدد الطلبات بهالموعد'),
      ),
      if (_window != null)
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('السماح بحجوزات جديدة'),
          value: _enabled,
          onChanged: _saving
              ? null
              : (value) => setState(() => _enabled = value),
        ),
      if (_error case final error?)
        Text(error, style: const TextStyle(color: AppDesign.danger)),
      FilledButton(
        onPressed: _saving ? null : _save,
        child: Text(_saving ? 'جاري الحفظ…' : 'حفظ الموعد'),
      ),
    ],
  );
}
