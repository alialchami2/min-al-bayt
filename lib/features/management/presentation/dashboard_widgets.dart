import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/backend_api.dart';
import '../../../design/app_design.dart';
import '../../../design/buyer_icons.dart';
import '../../../design/design_widgets.dart';
import '../../checkout/presentation/checkout_widgets.dart';

class DashboardScaffold extends StatelessWidget {
  const DashboardScaffold({
    super.key,
    required this.title,
    required this.child,
    this.showBack = true,
    this.headerAction,
  });
  final String title;
  final Widget child;
  final bool showBack;
  final Widget? headerAction;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1050),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CheckoutHeader(
                title: title,
                onBack: showBack
                    ? () => context.canPop()
                          ? context.pop()
                          : context.goNamed('account')
                    : null,
                trailing: headerAction,
              ),
              Expanded(child: child),
            ],
          ),
        ),
      ),
    ),
  );
}

class DashboardTabs extends StatelessWidget {
  const DashboardTabs({super.key, required this.tabs, this.pendingOrders = 0});
  final int pendingOrders;
  final List<(String, BuyerGlyph, Widget)> tabs;
  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: tabs.length,
    child: Column(
      children: [
        TabBar(
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          dividerColor: AppDesign.outline,
          labelColor: AppDesign.brand,
          indicatorColor: AppDesign.brand,
          tabs: [
            for (final (label, glyph, _) in tabs)
              Tab(
                icon: glyph == BuyerGlyph.orders && pendingOrders > 0
                    ? Badge.count(
                        count: pendingOrders,
                        child: BuyerGlyphIcon(glyph, size: 20),
                      )
                    : BuyerGlyphIcon(glyph, size: 20),
                text: label,
              ),
          ],
        ),
        Expanded(
          child: TabBarView(
            children: [for (final (_, _, child) in tabs) child],
          ),
        ),
      ],
    ),
  );
}

class DashboardIntro extends StatelessWidget {
  const DashboardIntro({
    super.key,
    required this.title,
    required this.detail,
    required this.glyph,
    this.action,
  });
  final String title;
  final String detail;
  final BuyerGlyph glyph;
  final Widget? action;
  @override
  Widget build(BuildContext context) => DesignSurface(
    border: null,
    color: AppDesign.softGreen,
    radius: AppDesign.largeRadius,
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Row(
        spacing: 13,
        children: [
          CircleAvatar(
            radius: 24,
            backgroundColor: AppDesign.brand,
            child: BuyerGlyphIcon(glyph, size: 26, color: Colors.white),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    color: AppDesign.brand,
                  ),
                ),
                Text(detail, style: const TextStyle(color: AppDesign.mutedInk)),
                if (action case final button?) button,
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class DashboardList extends StatelessWidget {
  const DashboardList({
    super.key,
    required this.result,
    required this.reload,
    required this.header,
    required this.empty,
    required this.item,
  });
  final AsyncValue<List<ApiObject>> result;
  final VoidCallback reload;
  final Widget header;
  final String empty;
  final Widget Function(ApiObject row) item;
  @override
  Widget build(BuildContext context) {
    final rows = result.value;
    return RefreshIndicator(
      onRefresh: () async => reload(),
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        itemCount: 1 + (rows?.length ?? 0),
        itemBuilder: (context, index) {
          if (index > 0) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: item(rows![index - 1]),
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              header,
              const SizedBox(height: 15),
              if (result.isLoading && rows == null)
                const LinearProgressIndicator(),
              if (result.hasError)
                TextButton.icon(
                  onPressed: reload,
                  icon: const BuyerGlyphIcon(BuyerGlyph.refresh),
                  label: Text(apiMessage(result.error!)),
                ),
              if (rows?.isEmpty == true)
                Padding(padding: const EdgeInsets.all(16), child: Text(empty)),
            ],
          );
        },
      ),
    );
  }
}

class DashboardCard extends StatelessWidget {
  const DashboardCard({
    super.key,
    required this.title,
    this.subtitle,
    this.status,
    this.children = const [],
  });
  final String title;
  final String? subtitle;
  final String? status;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => DesignSurface(
    radius: AppDesign.largeRadius,
    child: Padding(
      padding: const EdgeInsets.all(15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          Row(
            spacing: 8,
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (status case final label?)
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppDesign.softGreen,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    child: Text(
                      label,
                      style: const TextStyle(
                        color: AppDesign.brand,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          if (subtitle case final text? when text.isNotEmpty)
            Text(text, style: const TextStyle(color: AppDesign.mutedInk)),
          ...children,
        ],
      ),
    ),
  );
}

class DashboardField {
  const DashboardField(
    this.key,
    this.label, {
    this.initial = '',
    this.limit = 200,
    this.required = false,
    this.integer = false,
    this.minimum = 0,
    this.maximum,
    this.maxLines = 1,
    this.hint,
  });
  final String key;
  final String label;
  final String initial;
  final int limit;
  final bool required;
  final bool integer;
  final int minimum;
  final int? maximum;
  final int maxLines;
  final String? hint;
}

Future<bool?> dashboardForm(
  BuildContext context, {
  required String title,
  required List<DashboardField> fields,
  required Future<void> Function(ApiObject values) onSave,
  List<ApiObject>? options,
  String? optionLabel,
  String? optionValue,
  String? optionKey,
  bool optionRequired = false,
  bool? active,
  Widget? attachment,
  String submitLabel = 'حفظ',
}) => showModalBottomSheet<bool>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  constraints: const BoxConstraints(maxWidth: 600),
  builder: (context) => DashboardForm(
    title: title,
    fields: fields,
    onSave: onSave,
    onSaved: () => Navigator.pop(context, true),
    options: options,
    optionLabel: optionLabel,
    optionValue: optionValue,
    optionKey: optionKey,
    optionRequired: optionRequired,
    active: active,
    attachment: attachment,
    submitLabel: submitLabel,
  ),
);

class DashboardForm extends StatefulWidget {
  const DashboardForm({
    super.key,
    required this.title,
    required this.fields,
    required this.onSave,
    required this.onSaved,
    this.options,
    this.optionLabel,
    this.optionValue,
    this.optionKey,
    this.optionRequired = false,
    this.active,
    this.attachment,
    this.notice,
    this.submitLabel = 'حفظ',
  });
  final String title;
  final List<DashboardField> fields;
  final Future<void> Function(ApiObject) onSave;
  final VoidCallback onSaved;
  final List<ApiObject>? options;
  final String? optionLabel;
  final String? optionValue;
  final String? optionKey;
  final bool optionRequired;
  final bool? active;
  final Widget? attachment;
  final Widget? notice;
  final String submitLabel;
  @override
  State<DashboardForm> createState() => _DashboardFormState();
}

class _DashboardFormState extends State<DashboardForm> {
  final _form = GlobalKey<FormState>();
  late final _controllers = {
    for (final field in widget.fields)
      field.key: TextEditingController(text: field.initial),
  };
  late String? _option =
      widget.options?.any((row) => apiId(row) == widget.optionValue) == true
      ? widget.optionValue
      : null;
  late bool _active = widget.active ?? false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onSave({
        for (final field in widget.fields) field.key: _value(field),
        if (widget.optionKey case final key?) key: _option,
        if (widget.active != null) 'is_active': _active,
      });
      if (mounted) widget.onSaved();
    } on Exception catch (error) {
      if (mounted) setState(() => _error = apiMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Object? _value(DashboardField field) {
    final text = _controllers[field.key]!.text.trim();
    if (text.isEmpty) return null;
    if (field.integer) return int.parse(text);
    return text;
  }

  String? _validate(DashboardField field, String? raw) {
    final value = raw?.trim() ?? '';
    if (value.isEmpty) return field.required ? 'هذا الحقل مطلوب.' : null;
    if (field.integer) {
      final number = int.tryParse(value);
      final maximum = field.maximum;
      if (number == null ||
          number < field.minimum ||
          (maximum != null && number > maximum)) {
        return maximum == null
            ? 'أدخل رقماً صحيحاً من ${field.minimum} أو أكثر.'
            : 'أدخل رقماً صحيحاً من ${field.minimum} إلى $maximum.';
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        19,
        21,
        19,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 10,
          children: [
            Text(
              widget.title,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
            ),
            if (widget.notice case final notice?) notice,
            if (widget.options case final options?)
              DropdownButtonFormField<String>(
                initialValue: _option ?? '',
                decoration: InputDecoration(labelText: widget.optionLabel),
                isExpanded: true,
                items: [
                  DropdownMenuItem(
                    value: '',
                    child: Text(
                      widget.optionRequired ? 'اختار من القائمة' : 'بدون تصنيف',
                    ),
                  ),
                  for (final option in options)
                    DropdownMenuItem(
                      value: apiId(option),
                      child: Text(apiText(option['name_ar'])),
                    ),
                ],
                onChanged: _busy || (widget.optionRequired && options.isEmpty)
                    ? null
                    : (value) =>
                          setState(() => _option = value == '' ? null : value),
                validator: (value) =>
                    widget.optionRequired && (value == null || value.isEmpty)
                    ? 'اختار من القائمة.'
                    : null,
              ),
            for (final field in widget.fields)
              TextFormField(
                controller: _controllers[field.key],
                maxLength: field.limit,
                enabled: !_busy,
                maxLines: field.maxLines,
                keyboardType: field.integer
                    ? TextInputType.number
                    : field.maxLines > 1
                    ? TextInputType.multiline
                    : TextInputType.text,
                decoration: InputDecoration(
                  labelText: field.label,
                  hintText: field.hint,
                  counterText: '',
                ),
                validator: (value) => _validate(field, value),
              ),
            if (widget.active != null)
              SwitchListTile(
                value: _active,
                onChanged: _busy
                    ? null
                    : (value) => setState(() => _active = value),
                title: const Text('ظاهر بقائمة المطبخ'),
              ),
            if (widget.attachment case final attachment?)
              IgnorePointer(ignoring: _busy, child: attachment),
            if (_error case final text?)
              Text(text, style: const TextStyle(color: AppDesign.danger)),
            FilledButton(
              onPressed:
                  _busy ||
                      (widget.optionRequired &&
                          widget.options?.isNotEmpty != true)
                  ? null
                  : _submit,
              child: Text(_busy ? 'جاري الحفظ…' : widget.submitLabel),
            ),
          ],
        ),
      ),
    ),
  );
}

String kitchenStatus(Object? status) => switch (status) {
  'pending' => 'بانتظار المراجعة',
  'under_review' => 'قيد المراجعة',
  'approved' => 'معتمد',
  'suspended' => 'موقوف',
  'rejected' => 'مرفوض',
  _ => 'حالة غير معروفة',
};

String cookOrderStatus(Object? status) => switch (status) {
  'placed' => 'طلب جديد',
  'accepted' => 'مقبول',
  'preparing' => 'قيد التحضير',
  'ready_for_pickup' => 'جاهز للاستلام',
  'picked_up' => 'استلمه المندوب',
  'delivered' => 'تم التوصيل',
  'rejected' => 'مرفوض',
  'canceled' || 'cancelled' => 'ملغى',
  'failed' => 'تعذّر التوصيل',
  _ => 'حالة غير معروفة',
};
