import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

enum BuyerGlyph {
  dailyCooking('daily-cooking'),
  appetizers('appetizers-stuffed'),
  bakedPastries('baked-pastries'),
  homemadeSweets('homemade-sweets'),
  pantry('pantry'),
  location('location'),
  favorites('favorites'),
  orders('orders'),
  language('language'),
  support('support'),
  care('shield-care'),
  feedback('feedback'),
  information('shield-info'),
  home.themed('home'),
  explore.themed('explore'),
  profile.themed('profile'),
  bell.themed('bell'),
  basket.themed('basket'),
  cart.themed('cart'),
  share.themed('share'),
  logout.themed('logout'),
  search.themed('search'),
  filters.themed('filters'),
  plus.themed('plus'),
  minus.themed('minus'),
  close.themed('close'),
  refresh.themed('refresh'),
  calendar.themed('calendar'),
  verified.themed('verified'),
  star.themed('star'),
  leaf.themed('leaf'),
  clock.themed('clock'),
  bicycle.themed('bicycle'),
  distance.themed('distance'),
  featured.themed('featured'),
  trash.themed('trash'),
  tag.themed('tag'),
  cash.themed('cash'),
  down.themed('chevron-right'),
  back.themed('chevron-right'),
  forward.themed('chevron-right');

  const BuyerGlyph(this.assetName) : inheritsColor = false;
  const BuyerGlyph.themed(this.assetName) : inheritsColor = true;

  final String assetName;
  final bool inheritsColor;
}

class BuyerGlyphIcon extends StatelessWidget {
  const BuyerGlyphIcon(this.glyph, {super.key, this.size = 24, this.color});

  final BuyerGlyph glyph;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final tint =
        color ?? (glyph.inheritsColor ? IconTheme.of(context).color : null);
    final icon = SvgPicture.asset(
      'assets/icons/${glyph.assetName}.svg',
      width: size,
      height: size,
      colorFilter: tint == null
          ? null
          : ColorFilter.mode(tint, BlendMode.srcIn),
      excludeFromSemantics: true,
      matchTextDirection: glyph == BuyerGlyph.forward,
    );

    final orientedIcon = switch (glyph) {
      BuyerGlyph.back when Directionality.of(context) == TextDirection.ltr =>
        Transform.flip(flipX: true, child: icon),
      BuyerGlyph.down => RotatedBox(quarterTurns: 1, child: icon),
      _ => icon,
    };
    return Center(widthFactor: 1, heightFactor: 1, child: orientedIcon);
  }
}
