import 'package:flutter_test/flutter_test.dart';
import 'package:fx_quiz_legends/core/models/fx_uid.dart';

void main() {
  test('accepts a valid FX UID', () {
    expect(FxUid.isValid('FX-7K3M9Q2A'), isTrue);
  });

  test('rejects ambiguous characters and wrong formats', () {
    expect(FxUid.isValid('FX-7K3M9Q2O'), isFalse); // O ambiguous
    expect(FxUid.isValid('FX-12345678'), isFalse); // 1 ambiguous
    expect(FxUid.isValid('7K3M9Q2A'), isFalse); // missing prefix
    expect(FxUid.isValid('FX-ABC'), isFalse); // too short
  });
}
