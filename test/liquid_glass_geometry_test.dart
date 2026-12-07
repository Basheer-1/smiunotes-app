import 'package:flutter_test/flutter_test.dart';
import 'package:smiunotes_mobile/theme/liquid_glass.dart';

void main() {
  test('inner radius subtracts the border and padding', () {
    expect(GlassShape.innerRadius(outer: 12, padding: 4, border: 0, natural: 12), 8);
    expect(GlassShape.innerRadius(outer: 12, padding: 4, border: 1, natural: 12), 7);
  });

  test('radius eases from half the outer radius to the natural radius', () {
    double at(double padding) => GlassShape.innerRadius(
      outer: 12, padding: padding, border: 1, natural: 10,
    );
    expect(at(5), 6);
    expect(at(14), 8);
    expect(at(23), 10);
    expect(at(40), 10);
  });
}
