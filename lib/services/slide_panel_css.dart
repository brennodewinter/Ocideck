import 'dart:math' as math;

import '../models/settings.dart';
import '../models/slide_format.dart';
import '../models/slide_style.dart';
import 'rich_text_layout.dart';

/// Places the chosen point on the image at the centre of the slide. The same
/// percentage offsets the box and positions the contained image within it.
({String translateX, String backgroundPosition}) slideLogoAnchorCss(
  double anchor,
) {
  if (anchor == 0.5) {
    return (translateX: '-50%', backgroundPosition: 'top center');
  }
  final position = '${(anchor * 100).toStringAsFixed(4)}%';
  return (translateX: '-$position', backgroundPosition: '$position top');
}

/// The outline shared by native slide preview, standalone HTML and Marp.
String roundedSlidePanelCss(
  String selector,
  ThemeProfile profile, {
  double slideAspect = kScreenSlideAspect,
  bool keepMarpPagination = false,
}) {
  final (logoTop, _) = logoSafeReserveEdges(
    1280,
    profile,
    slideAspect: slideAspect,
  );
  final alpha = (kSlidePanelOpacity * 100).round();
  final marpPagination = keepMarpPagination
      ? '''
$selector[data-marpit-pagination]::after{
  content:attr(data-marpit-pagination);width:auto;height:auto;
  display:flex;justify-content:flex-end;align-items:flex-end;padding:0 12px 6px}
'''
      : '';
  return '''
$selector::after{content:"";position:absolute;pointer-events:none;
  inset:${kSlidePanelInset}px ${kSlidePanelInset}px ${kSlidePanelBottomInset}px;
  border:${kSlidePanelBorderWidth}px solid
    color-mix(in srgb,${profile.accentColor} $alpha%,transparent);
  border-radius:0 ${kSlidePanelRadius}px 0 0;z-index:1}
$selector.logo-safe::after{top:${math.max(kSlidePanelInset, logoTop.round())}px}
$marpPagination''';
}
