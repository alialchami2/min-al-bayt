import 'package:flutter/material.dart';

import '../../../core/location/device_location.dart';
import '../../../design/app_design.dart';
import '../../../design/buyer_icons.dart';
import '../../checkout/presentation/delivery_location_field.dart';
import '../domain/kitchen_application.dart';

class KitchenLocationField extends StatefulWidget {
  const KitchenLocationField({
    super.key,
    this.initial,
    required this.onChanged,
    this.publicLocation = false,
  });

  final KitchenLocation? initial;
  final ValueChanged<KitchenLocation?> onChanged;
  final bool publicLocation;

  @override
  State<KitchenLocationField> createState() => _KitchenLocationFieldState();
}

class _KitchenLocationFieldState extends State<KitchenLocationField> {
  late bool _located = widget.initial != null;
  bool _locating = false;
  String? _error;

  Future<void> _locate() async {
    setState(() {
      _locating = true;
      _error = null;
    });
    try {
      final location = await currentDeviceLocation();
      if (!mounted) return;
      widget.onChanged(location);
      _located = true;
    } catch (error) {
      _error = deviceLocationError(error);
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 6,
    children: [
      Text(
        widget.publicLocation
            ? 'موقع المطبخ على الخريطة اختياري وبيظهر للزبائن بعد الحفظ.'
            : 'حدّد موقع المطبخ من مكانه. بعد الاعتماد رح يظهر موقعه الدقيق للزوّار على الخريطة.',
      ),
      OutlinedButton.icon(
        onPressed: _locating ? null : _locate,
        icon: const BuyerGlyphIcon(BuyerGlyph.location, size: 18),
        label: Text(
          _locating
              ? 'جاري تحديد موقع المطبخ…'
              : _located
              ? 'تحديث موقع المطبخ'
              : 'استخدم موقعي لتحديد المطبخ',
        ),
      ),
      if (!widget.publicLocation)
        TextButton(
          onPressed: _locating
              ? null
              : () async {
                  final pin = await enterMapPin(context);
                  if (!mounted || pin == null) return;
                  widget.onChanged(pin);
                  setState(() {
                    _located = true;
                    _error = null;
                  });
                },
          child: const Text('لصق موقع المطبخ من خرائط Google'),
        ),
      if (_located)
        Row(
          children: [
            const Expanded(child: Text('تم تحديد موقع المطبخ.')),
            if (widget.publicLocation)
              TextButton(
                onPressed: _locating
                    ? null
                    : () {
                        setState(() {
                          _located = false;
                          _error = null;
                        });
                        widget.onChanged(null);
                      },
                child: const Text('إزالة الموقع'),
              ),
          ],
        ),
      if (_error case final message?)
        Semantics(
          liveRegion: true,
          child: Text(message, style: const TextStyle(color: AppDesign.danger)),
        ),
    ],
  );
}
