import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:parcel_go/data/services/geocoding_service.dart';

void main() {
  test('zoom follows how precise the result is', () {
    expect(zoomForRank(30), 17); // ghar
    expect(zoomForRank(26), 17); // sarak
    expect(zoomForRank(22), 15); // mohalla
    expect(zoomForRank(16), 13); // shehar
    expect(zoomForRank(8), 11); // soobah
  });

  test('viewbox is a box around the map centre', () {
    expect(
      viewboxAround(const LatLng(31.45, 73.13)),
      '72.63,31.95,73.63,30.95',
    );
    expect(
      viewboxAround(const LatLng(31.45, 73.13), halfSizeDeg: 0.1),
      '73.03,31.55,73.23,31.35',
    );
  });

  test('fallback queries drop the most specific part first', () {
    expect(fallbackQueries('House 12, Street 4, Peoples Colony, Faisalabad'), [
      'Street 4, Peoples Colony, Faisalabad',
      'Peoples Colony, Faisalabad',
    ]);
    expect(fallbackQueries('Peoples Colony, Faisalabad'), ['Faisalabad']);
    expect(fallbackQueries('Faisalabad'), isEmpty);
    expect(fallbackQueries(' , Street 4 ,, Faisalabad '), ['Faisalabad']);
  });
}
