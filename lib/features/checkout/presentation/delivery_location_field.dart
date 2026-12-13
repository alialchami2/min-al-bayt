import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../core/location/device_location.dart';
import '../../../core/location/geo_point.dart';
import '../../../core/location/google_maps_bootstrap.dart';
import '../../../core/location/map_links.dart';
import '../../../design/app_design.dart';
import '../../../design/buyer_icons.dart';
import 'delivery_pin.dart';

Future<GeoPoint?> enterMapPin(BuildContext context) => showDialog<GeoPoint>(
  context: context,
  builder: (context) => const _CoordinatesDialog(),
);

class DeliveryLocationField extends StatelessWidget {
  const DeliveryLocationField({
    super.key,
    this.initial,
    this.enabled = true,
    required this.onSaved,
  });

  final GeoPoint? initial;
  final bool enabled;
  final FormFieldSetter<GeoPoint> onSaved;

  @override
  Widget build(BuildContext context) => FormField<GeoPoint>(
    initialValue: initial,
    enabled: enabled,
    onSaved: onSaved,
    autovalidateMode: AutovalidateMode.onUserInteraction,
    validator: (point) => point == null ? 'حدّد مكان التوصيل.' : null,
    builder: (field) => _LocationPicker(
      point: field.value,
      enabled: enabled,
      onChanged: field.didChange,
      validationError: field.errorText,
    ),
  );
}

class _LocationPicker extends StatefulWidget {
  const _LocationPicker({
    required this.point,
    required this.enabled,
    required this.onChanged,
    this.validationError,
  });

  final GeoPoint? point;
  final bool enabled;
  final ValueChanged<GeoPoint> onChanged;
  final String? validationError;

  @override
  State<_LocationPicker> createState() => _LocationPickerState();
}

class _LocationPickerState extends State<_LocationPicker> {
  static const _mapsKey = String.fromEnvironment('GOOGLE_MAPS_KEY');
  static const _damascus = LatLng(33.5138, 36.2765);
  static const _streetZoom = 17.0;
  late Future<BitmapDescriptor>? _mapPin = _mapsKey.isEmpty
      ? null
      : _prepareMap();
  GoogleMapController? _map;
  bool _locating = false;
  double? _accuracyMeters;
  String? _locationError;
  int _locationRequest = 0;

  Future<BitmapDescriptor> _prepareMap() async {
    await prepareGoogleMaps(_mapsKey);
    return DeliveryPin.bitmap();
  }

  void _pickPoint(GeoPoint point) {
    if (!widget.enabled) return;
    setState(() {
      _locationRequest++;
      _locating = false;
      _locationError = null;
      _accuracyMeters = null;
    });
    widget.onChanged(point);
  }

  void _pickFromMap(LatLng coordinate) {
    final point = parseGeoPoint(coordinate.latitude, coordinate.longitude);
    if (point != null) _pickPoint(point);
  }

  Future<void> _useDeviceLocation() async {
    final request = ++_locationRequest;
    setState(() {
      _locating = true;
      _locationError = null;
    });
    try {
      final (:point, :accuracyMeters) = await currentDeviceLocationFix();
      if (!mounted || request != _locationRequest || !widget.enabled) return;
      _accuracyMeters = accuracyMeters;
      widget.onChanged(point);
      if (!googleMapsAuthFailed.value) {
        await _map?.moveCamera(
          CameraUpdate.newLatLngZoom(
            LatLng(point.latitude, point.longitude),
            _streetZoom,
          ),
        );
      }
    } catch (error) {
      if (mounted && request == _locationRequest) {
        _locationError = deviceLocationError(error);
      }
    } finally {
      if (mounted && request == _locationRequest) {
        setState(() => _locating = false);
      }
    }
  }

  Future<void> _pasteCoordinates() async {
    final point = await enterMapPin(context);
    if (mounted && point != null) _pickPoint(point);
  }

  Future<void> _viewInGoogleMaps(LatLng point) async {
    try {
      if (await openGoogleMaps('${point.latitude},${point.longitude}')) return;
    } on Exception {
      // The selected pin stays available in the picker.
    }
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('تعذّر فتح خرائط Google.')));
    }
  }

  Widget _mapFallback({required bool canRetry}) => DecoratedBox(
    decoration: BoxDecoration(
      color: AppDesign.inset,
      borderRadius: BorderRadius.circular(AppDesign.cardRadius),
    ),
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 6,
        children: [
          const Text('خريطة Google غير متاحة حالياً.'),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              if (widget.point == null)
                TextButton(
                  onPressed: () => _viewInGoogleMaps(_damascus),
                  child: const Text('فتح خرائط Google'),
                ),
              if (widget.enabled)
                TextButton(
                  onPressed: _pasteCoordinates,
                  child: const Text('إدخال إحداثيات الدبوس'),
                ),
              if (canRetry)
                TextButton(
                  onPressed: () => setState(() => _mapPin = _prepareMap()),
                  child: const Text('إعادة تحميل الخريطة'),
                ),
            ],
          ),
        ],
      ),
    ),
  );

  Widget _buildGoogleMap(BuildContext context, BitmapDescriptor icon) {
    final point = widget.point;
    final pin = point == null ? null : LatLng(point.latitude, point.longitude);
    final accuracy = _accuracyMeters;
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppDesign.cardRadius),
      child: SizedBox(
        height: (MediaQuery.sizeOf(context).height * .32).clamp(180.0, 260.0),
        child: Semantics(
          label: 'خريطة عنوان التوصيل',
          child: GoogleMap(
            initialCameraPosition: CameraPosition(
              target: pin ?? _damascus,
              zoom: pin == null ? 13 : _streetZoom,
            ),
            onMapCreated: (controller) => _map = controller,
            onTap: widget.enabled ? _pickFromMap : null,
            minMaxZoomPreference: const MinMaxZoomPreference(3, 21),
            webGestureHandling: WebGestureHandling.cooperative,
            tiltGesturesEnabled: false,
            rotateGesturesEnabled: false,
            myLocationButtonEnabled: false,
            mapToolbarEnabled: false,
            markers: {
              if (pin != null)
                Marker(
                  markerId: const MarkerId('delivery-pin'),
                  position: pin,
                  icon: icon,
                  draggable: widget.enabled,
                  onDragEnd: _pickFromMap,
                ),
            },
            circles: {
              if (pin != null && accuracy != null)
                Circle(
                  circleId: const CircleId('delivery-accuracy'),
                  center: pin,
                  radius: accuracy,
                  fillColor: AppDesign.brand.withValues(alpha: .16),
                  strokeColor: AppDesign.brand,
                  strokeWidth: 1,
                ),
            },
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final point = widget.point;
    final accuracy = _accuracyMeters;
    final mapPin = _mapPin;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        OutlinedButton.icon(
          onPressed: !widget.enabled || _locating ? null : _useDeviceLocation,
          icon: _locating
              ? const SizedBox.square(
                  dimension: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.my_location_rounded, size: 19),
          label: Text(_locating ? 'جاري تحديد موقعك…' : 'استخدم موقعي'),
        ),
        if (mapPin != null)
          FutureBuilder<BitmapDescriptor>(
            future: mapPin,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const LinearProgressIndicator();
              }
              final icon = snapshot.data;
              if (icon == null) return _mapFallback(canRetry: true);
              return ValueListenableBuilder<bool>(
                valueListenable: googleMapsAuthFailed,
                builder: (context, failed, _) => failed
                    ? _mapFallback(canRetry: false)
                    : _buildGoogleMap(context, icon),
              );
            },
          )
        else if (point == null)
          _mapFallback(canRetry: false),
        if (point != null) ...[
          const Row(
            spacing: 8,
            children: [
              DeliveryPin(),
              Expanded(child: Text('تم تحديد مكان التوصيل.')),
            ],
          ),
          if (accuracy != null)
            Semantics(
              liveRegion: true,
              child: Text(
                'دقّة موقع الجهاز حوالي ${accuracy.ceil()} متر.',
                style: const TextStyle(color: AppDesign.mutedInk),
              ),
            ),
          Wrap(
            spacing: 8,
            children: [
              TextButton.icon(
                onPressed: () =>
                    _viewInGoogleMaps(LatLng(point.latitude, point.longitude)),
                icon: const BuyerGlyphIcon(BuyerGlyph.location, size: 17),
                label: const Text('عرض الدبوس بخرائط Google'),
              ),
              if (mapPin == null && widget.enabled)
                TextButton(
                  onPressed: _pasteCoordinates,
                  child: const Text('تعديل إحداثيات الدبوس'),
                ),
            ],
          ),
        ],
        if (_locationError ?? widget.validationError case final error?)
          Semantics(
            liveRegion: true,
            child: Text(error, style: const TextStyle(color: AppDesign.danger)),
          ),
      ],
    );
  }
}

class _CoordinatesDialog extends StatefulWidget {
  const _CoordinatesDialog();

  @override
  State<_CoordinatesDialog> createState() => _CoordinatesDialogState();
}

class _CoordinatesDialogState extends State<_CoordinatesDialog> {
  final _form = GlobalKey<FormState>();
  GeoPoint? _point;

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('إحداثيات الدبوس'),
    content: Form(
      key: _form,
      child: TextFormField(
        textDirection: TextDirection.ltr,
        autofocus: true,
        decoration: const InputDecoration(hintText: '33.5138, 36.2765'),
        validator: (value) {
          final input = value?.trim() ?? '';
          final uri = Uri.tryParse(input);
          final coordinates =
              (uri?.host == 'www.google.com'
                      ? uri?.queryParameters['query'] ?? input
                      : input)
                  .split(',');
          _point = coordinates.length == 2
              ? parseGeoPoint(coordinates.first.trim(), coordinates.last.trim())
              : null;
          return _point == null ? 'الصق إحداثيات الدبوس من Google Maps.' : null;
        },
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('رجوع'),
      ),
      FilledButton(
        onPressed: () {
          if (_form.currentState!.validate()) Navigator.pop(context, _point);
        },
        child: const Text('تحديد الدبوس'),
      ),
    ],
  );
}
