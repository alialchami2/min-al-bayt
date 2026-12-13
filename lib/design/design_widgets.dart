import 'package:flutter/material.dart';

import 'app_design.dart';
import 'buyer_icons.dart';

class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.width = 76});

  final double width;

  @override
  Widget build(BuildContext context) {
    final imageWidth = width / .675;
    final imageHeight = imageWidth * (1029 / 1528);
    return SizedBox(
      width: width,
      height: width * .84,
      child: ClipRect(
        child: OverflowBox(
          minWidth: imageWidth,
          maxWidth: imageWidth,
          minHeight: imageHeight,
          maxHeight: imageHeight,
          child: Image.asset(
            'assets/brand/min-al-bayt-transparent.png',
            semanticLabel: 'من البيت',
          ),
        ),
      ),
    );
  }
}

class DesignSurface extends StatelessWidget {
  const DesignSurface({
    super.key,
    required this.child,
    this.color = AppDesign.card,
    this.radius = AppDesign.cardRadius,
    this.border = AppDesign.outline,
    this.shadow = false,
  });

  final Widget child;
  final Color color;
  final double radius;
  final Color? border;
  final bool shadow;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(radius),
      border: border == null ? null : Border.all(color: border!),
      boxShadow: shadow ? AppDesign.cardShadow : null,
    ),
    child: child,
  );
}

class DesignPhoto extends StatelessWidget {
  const DesignPhoto({
    super.key,
    required this.source,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
    this.isPortrait = false,
  });

  final String source;
  final BoxFit fit;
  final Alignment alignment;
  final bool isPortrait;

  @override
  Widget build(BuildContext context) {
    final placeholder = Padding(
      padding: EdgeInsets.all(isPortrait ? 4 : 8),
      child: const Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: ExcludeSemantics(child: BrandMark(width: 116)),
        ),
      ),
    );
    final image = _imageProvider(source.trim());
    if (image == null) return placeholder;

    return Image(
      image: image,
      fit: fit,
      alignment: alignment,
      errorBuilder: (_, _, _) => placeholder,
      excludeFromSemantics: true,
    );
  }

  ImageProvider<Object>? _imageProvider(String source) {
    if (source.isEmpty) return null;
    if (source.startsWith('data:image/jpeg;base64,')) {
      try {
        return MemoryImage(UriData.parse(source).contentAsBytes());
      } on FormatException {
        return null;
      }
    }
    return source.startsWith('assets/')
        ? AssetImage(source)
        : NetworkImage(source);
  }
}

class CookPortrait extends StatelessWidget {
  const CookPortrait({super.key, required this.source, this.size = 68});

  final String source;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(AppDesign.cardRadius),
      child: DesignPhoto(
        source: source,
        alignment: const Alignment(0, -.25),
        isPortrait: true,
      ),
    ),
  );
}

class BuyerNavigation extends StatelessWidget {
  const BuyerNavigation({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
  });

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;

  static const _destinations = [
    (BuyerGlyph.home, 'الرئيسية'),
    (BuyerGlyph.explore, 'استكشف'),
    (BuyerGlyph.orders, 'طلباتي'),
    (BuyerGlyph.profile, 'حسابي'),
  ];

  @override
  Widget build(BuildContext context) => NavigationBarTheme(
    data: NavigationBarThemeData(
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return TextStyle(
          fontSize: 13,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          color: selected ? AppDesign.brand : AppDesign.mutedInk,
        );
      }),
    ),
    child: NavigationBar(
      height: 68,
      elevation: 0,
      backgroundColor: AppDesign.inset,
      indicatorColor: AppDesign.softGreen,
      selectedIndex: selectedIndex,
      onDestinationSelected: onDestinationSelected,
      destinations: [
        for (final (glyph, label) in _destinations)
          NavigationDestination(
            icon: BuyerGlyphIcon(glyph, size: 26, color: AppDesign.mutedInk),
            selectedIcon: BuyerGlyphIcon(
              glyph,
              size: 26,
              color: AppDesign.brand,
            ),
            label: label,
          ),
      ],
    ),
  );
}
