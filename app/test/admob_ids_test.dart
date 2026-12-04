import 'package:flutter_test/flutter_test.dart';

import 'package:fx_quiz_legends/core/services/app_open_ad_service.dart';
import 'package:fx_quiz_legends/core/services/rewarded_ad_service.dart';
import 'package:fx_quiz_legends/core/widgets/banner_ad_widget.dart';

/// Guards the v0.4.0 AdMob rotation: the release unit ids must be the
/// new ones supplied for this version, never the retired v0.3.x ids,
/// and never the Google test units. (Debug builds still serve the test
/// units via [AppOpenAdService.unitId] / [RewardedAdService.unitId].)
void main() {
  test('App Open release unit is the new v0.4.0 id', () {
    expect(AppOpenAdService.releaseUnitId,
        'ca-app-pub-4252845026531841/2340536846');
    expect(AppOpenAdService.releaseUnitId,
        isNot('ca-app-pub-4252845026531841/2275308842'));
    expect(AppOpenAdService.releaseUnitId,
        isNot('ca-app-pub-3940256099942544/3419835294'));
  });

  test('Rewarded release unit is the new v0.4.0 id', () {
    expect(RewardedAdService.releaseUnitId,
        'ca-app-pub-4252845026531841/8255208503');
    expect(RewardedAdService.releaseUnitId,
        isNot('ca-app-pub-4252845026531841/2385834530'));
    expect(RewardedAdService.releaseUnitId,
        isNot('ca-app-pub-3940256099942544/5224354917'));
  });

  test('Banner release unit is the supplied production id', () {
    expect(
        BannerAdWidget.releaseUnitId, 'ca-app-pub-4252845026531841/8897867021');
    expect(BannerAdWidget.releaseUnitId,
        isNot('ca-app-pub-3940256099942544/6300978111'));
  });
}
