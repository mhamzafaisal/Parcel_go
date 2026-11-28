import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import '../models/place_result.dart';

final geocodingServiceProvider = Provider<GeocodingService>(
  (ref) => GeocodingService(),
);

class GeocodingException implements Exception {
  final String message;
  const GeocodingException(this.message);
}

/// Ek search ka natija: jagah aur uska "darja" (ghar, sarak, mohalla, shehar)
class SearchHit {
  final PlaceResult place;
  final int rank;
  const SearchHit({required this.place, required this.rank});

  double get zoom => zoomForRank(rank);
}

class SearchResult {
  final List<SearchHit> hits;

  /// Poora address nahi mila, aas paas ka ilaqa dikhaya gaya
  final bool approximate;
  const SearchResult(this.hits, this.approximate);
}

/// Nominatim ke place_rank se map ka zoom: ghar/sarak par qareeb, shehar par door
double zoomForRank(int rank) {
  if (rank >= 26) return 17;
  if (rank >= 20) return 15;
  if (rank >= 16) return 13;
  return 11;
}

/// Search ko is point ke aas paas ki taraf jhukane ke liye "viewbox"
/// (left, top, right, bottom). 2 ashariya tak gol taake cache kaam kare.
String viewboxAround(LatLng c, {double halfSizeDeg = 0.5}) {
  final left = (c.longitude - halfSizeDeg).toStringAsFixed(2);
  final right = (c.longitude + halfSizeDeg).toStringAsFixed(2);
  final top = (c.latitude + halfSizeDeg).toStringAsFixed(2);
  final bottom = (c.latitude - halfSizeDeg).toStringAsFixed(2);
  return '$left,$top,$right,$bottom';
}

/// "Ghar 12, Gali 4, Mohalla, Shehar" ka naakam hone par aasan hote hue
/// chhote sawal: pehla (sab se khaas) hissa hata kar. Zyada se zyada [maxTries].
List<String> fallbackQueries(String query, {int maxTries = 2}) {
  final parts = query
      .split(',')
      .map((p) => p.trim())
      .where((p) => p.isNotEmpty)
      .toList();
  final result = <String>[];
  for (var i = 1; i < parts.length && result.length < maxTries; i++) {
    result.add(parts.sublist(i).join(', '));
  }
  return result;
}

/// Nominatim (OpenStreetMap) ke rules: 1 request/second, cache, app ki pehchaan,
/// aur type karte waqt autocomplete nahi (sirf Enter par search).
class GeocodingService {
  static const _host = 'nominatim.openstreetmap.org';
  static const _countryCodes =
      'pk'; // search sirf is mulk mein. Badalna ho to yahan.
  static const _minGap = Duration(milliseconds: 1100);

  final _client = http.Client();
  final _cache = <String, dynamic>{};
  DateTime _last = DateTime.fromMillisecondsSinceEpoch(0);
  Future<void> _queue = Future.value();

  /// Saari requests ek line mein chalti hain, har ek ke beech kam az kam 1.1 second
  Future<T> _throttled<T>(Future<T> Function() task) {
    final completer = Completer<T>();
    _queue = _queue.then((_) async {
      final wait = _minGap - DateTime.now().difference(_last);
      if (wait > Duration.zero) await Future.delayed(wait);
      try {
        completer.complete(await task());
      } catch (e, s) {
        completer.completeError(e, s);
      }
      _last = DateTime.now();
    });
    return completer.future;
  }

  Future<dynamic> _getJson(String path, Map<String, String> params) async {
    final uri = Uri.https(_host, path, params);
    final key = uri.toString();
    if (_cache.containsKey(key)) return _cache[key];

    try {
      final data = await _throttled(() async {
        final res = await _client
            .get(
              uri,
              headers: {
                // Browser User-Agent set nahi karne deta, wahan Referer khud jata hai
                if (!kIsWeb)
                  'User-Agent': 'ParcelGo/1.0 (com.hamza.parcelgo.parcel_go)',
              },
            )
            .timeout(const Duration(seconds: 12));
        if (res.statusCode != 200) {
          throw const GeocodingException(
            'Address service is busy. Please try again in a moment.',
          );
        }
        return jsonDecode(res.body);
      });
      _cache[key] = data;
      return data;
    } on GeocodingException {
      rethrow;
    } catch (_) {
      throw const GeocodingException(
        'Could not reach the address service. Check your internet.',
      );
    }
  }

  /// [near]: is jagah ke aas paas ke natayej ko tarjeeh
  Future<List<SearchHit>> search(String query, {LatLng? near}) async {
    final q = query.trim();
    if (q.length < 3) return [];
    final data = await _getJson('/search', {
      'q': q,
      'format': 'jsonv2',
      'limit': '5',
      'countrycodes': _countryCodes,
      'accept-language': 'en',
      if (near != null) 'viewbox': viewboxAround(near),
    });
    return (data as List)
        .map(
          (e) => SearchHit(
            place: PlaceResult(
              address: e['display_name'] as String,
              latitude: double.parse(e['lat'] as String),
              longitude: double.parse(e['lon'] as String),
            ),
            rank: (e['place_rank'] as num?)?.toInt() ?? 30,
          ),
        )
        .toList();
  }

  /// Pehle poora address, na mile to aasan karte hue (gali ya ghar hata kar)
  Future<SearchResult> searchSmart(String query, {LatLng? near}) async {
    final first = await search(query, near: near);
    if (first.isNotEmpty) return SearchResult(first, false);
    for (final q in fallbackQueries(query)) {
      final hits = await search(q, near: near);
      if (hits.isNotEmpty) return SearchResult(hits, true);
    }
    return const SearchResult([], false);
  }

  Future<String?> reverse(LatLng point) async {
    final data = await _getJson('/reverse', {
      'lat': point.latitude.toStringAsFixed(5),
      'lon': point.longitude.toStringAsFixed(5),
      'format': 'jsonv2',
      'zoom': '18',
      'accept-language': 'en',
    });
    if (data is Map && data['display_name'] is String) {
      return data['display_name'] as String;
    }
    return null;
  }
}
