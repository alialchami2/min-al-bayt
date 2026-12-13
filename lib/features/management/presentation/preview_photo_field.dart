import 'package:flutter/material.dart';

import '../../../design/app_design.dart';
import '../../../design/design_widgets.dart';
import 'preview_photo_picker_stub.dart'
    if (dart.library.js_interop) 'preview_photo_picker_web.dart';

enum PreviewPhotoKind {
  dish('صورة', 'الصورة', 512),
  portrait('صورة شخصية', 'الصورة الشخصية', 512),
  cover('غلاف', 'الغلاف', 960);

  const PreviewPhotoKind(this.choice, this.label, this.maxSide);

  final String choice;
  final String label;
  final int maxSide;
}

class PreviewPhotoField extends StatefulWidget {
  const PreviewPhotoField({
    super.key,
    required this.label,
    required this.photo,
    required this.onChanged,
    this.kind = PreviewPhotoKind.dish,
  });

  final String label;
  final String photo;
  final ValueChanged<String> onChanged;
  final PreviewPhotoKind kind;

  @override
  State<PreviewPhotoField> createState() => _PreviewPhotoFieldState();
}

class _PreviewPhotoFieldState extends State<PreviewPhotoField> {
  bool _picking = false;
  String? _error;

  Future<void> _pick(FormFieldState<String> field) async {
    setState(() {
      _picking = true;
      _error = null;
    });
    try {
      final path = await pickPreviewPhoto(maxSide: widget.kind.maxSide);
      if (mounted && path != null) _change(field, path);
    } catch (_) {
      if (mounted)
        setState(
          () =>
              _error = 'اختار صورة JPG أو PNG أو WebP بحجم أقل من 20 ميغابايت.',
        );
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  void _change(FormFieldState<String> field, String path) {
    if (_error != null) setState(() => _error = null);
    field.didChange(path);
    widget.onChanged(path);
  }

  @override
  Widget build(BuildContext context) => FormField<String>(
    initialValue: widget.photo,
    validator: (_) => _picking ? 'لحظة لحتى تجهز الصورة.' : null,
    builder: (field) {
      final photo = field.value?.trim() ?? '';
      final kind = widget.kind;
      final showPickerOnly = photo.isEmpty && kind != PreviewPhotoKind.dish;
      final picker = OutlinedButton(
        onPressed: _picking ? null : () => _pick(field),
        child: Text(
          _picking
              ? 'عم نجهّز الصورة…'
              : photo.isEmpty
              ? 'اختار ${kind.choice}'
              : 'غيّر ${kind.label}',
        ),
      );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 6,
        children: [
          if (showPickerOnly)
            SizedBox(width: double.infinity, child: picker)
          else ...[
            Text(
              widget.label,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            Row(
              spacing: 10,
              children: [
                if (photo.isNotEmpty)
                  if (kind == PreviewPhotoKind.portrait)
                    CookPortrait(source: photo)
                  else
                    SizedBox(
                      height: 70,
                      width: kind == PreviewPhotoKind.cover ? 122 : 70,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: DesignPhoto(source: photo),
                      ),
                    ),
                Expanded(
                  child: Wrap(
                    spacing: 4,
                    children: [
                      picker,
                      if (photo.isNotEmpty)
                        TextButton(
                          onPressed: _picking ? null : () => _change(field, ''),
                          child: Text('شيل ${kind.label}'),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ],
          if ((_error ?? field.errorText) case final error?)
            Text(error, style: const TextStyle(color: AppDesign.danger)),
        ],
      );
    },
  );
}
