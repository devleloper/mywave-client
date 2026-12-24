import 'dart:collection';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show compute, kIsWeb;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'mywave_tokens.dart';

CoverPalette _extractRgbaInIsolate(({Uint8List rgba, String coverKey}) args) {
  return CoverPaletteService.extractFromRgba(
    args.rgba,
    coverKey: args.coverKey,
  );
}

/// Off-frame cover palette extractor with bounded LRU cache and stale-request protection.
/// Never derives colors from track titles; computes palettes strictly from decoded pixels.
class CoverPaletteService {
  final int maxCacheEntries;
  final http.Client _httpClient;
  final LinkedHashMap<String, CoverPalette> _cache = LinkedHashMap();

  CoverPaletteService({
    this.maxCacheEntries = 64,
    http.Client? httpClient,
  }) : _httpClient = httpClient ?? http.Client();

  CoverPalette? getCached(String coverKey) {
    final hit = _cache.remove(coverKey);
    if (hit != null) {
      _cache[coverKey] = hit;
    }
    return hit;
  }

  void clearCache() => _cache.clear();

  /// Computes a palette from raw RGBA8888 pixel bytes (expected ~64x64).
  /// Pure synchronous algorithm suitable for unit testing and isolate offloading.
  static CoverPalette extractFromRgba(
    Uint8List rgba, {
    required String coverKey,
  }) {
    if (rgba.length < 4) {
      return CoverPalette.fallback;
    }

    // 24 hue buckets (15 deg each) weighting expressive mid-luminance pixels.
    final bucketWeights = List<double>.filled(24, 0.0);
    final bucketR = List<double>.filled(24, 0.0);
    final bucketG = List<double>.filled(24, 0.0);
    final bucketB = List<double>.filled(24, 0.0);
    final bucketSat = List<double>.filled(24, 0.0);

    var validPixels = 0;
    var chromaticPixels = 0;
    var brightPixels = 0;

    for (var i = 0; i + 3 < rgba.length; i += 4) {
      final a = rgba[i + 3];
      if (a < 180) continue; // Discard transparency
      validPixels++;

      final r = rgba[i];
      final g = rgba[i + 1];
      final b = rgba[i + 2];

      final color = Color.fromARGB(255, r, g, b);
      final hsl = HSLColor.fromColor(color);
      if (hsl.lightness > 0.92) {
        brightPixels++;
        continue;
      }
      if (hsl.lightness < 0.06) continue;
      if (hsl.saturation < 0.14) continue; // Ignore monochrome / neutral gray noise

      chromaticPixels++;
      final bucket = ((hsl.hue % 360.0) / 15.0).floor().clamp(0, 23);
      final lumaWeight = 1.0 - (hsl.lightness - 0.5).abs() * 1.4;
      final weight = (0.3 + hsl.saturation * 1.6) * math.max(0.2, lumaWeight);

      bucketWeights[bucket] += weight;
      bucketR[bucket] += r * weight;
      bucketG[bucket] += g * weight;
      bucketB[bucket] += b * weight;
      bucketSat[bucket] += hsl.saturation * weight;
    }

    // Monochrome, empty, or overexposed artwork falls back to #293538 + brand cyan.
    if (validPixels == 0 ||
        chromaticPixels < math.max(4, (validPixels * 0.03).floor()) ||
        brightPixels > validPixels * 0.90) {
      return CoverPalette(
        base: MyWaveBaseColors.darkBackground,
        deepTone: MyWaveBaseColors.fallbackDeepTone,
        light: const Color(0xFF14747A),
        accent: MyWaveBaseColors.darkAction,
        isFallback: true,
        coverKey: coverKey,
      );
    }

    // Find primary dominant bucket
    var primaryIdx = 0;
    for (var i = 1; i < 24; i++) {
      if (bucketWeights[i] > bucketWeights[primaryIdx]) {
        primaryIdx = i;
      }
    }

    // Find secondary expressive bucket at least 2 buckets away if available
    var secondaryIdx = primaryIdx;
    var bestSecondaryScore = -1.0;
    for (var i = 0; i < 24; i++) {
      final dist = math.min((i - primaryIdx).abs(), 24 - (i - primaryIdx).abs());
      if (dist < 2 || bucketWeights[i] <= 0) continue;
      final avgSat = bucketSat[i] / bucketWeights[i];
      final score = bucketWeights[i] * (0.6 + avgSat);
      if (score > bestSecondaryScore) {
        bestSecondaryScore = score;
        secondaryIdx = i;
      }
    }

    Color avgColor(int idx) {
      final w = bucketWeights[idx];
      if (w <= 0) return MyWaveBaseColors.fallbackDeepTone;
      return Color.fromARGB(
        255,
        (bucketR[idx] / w).round().clamp(0, 255),
        (bucketG[idx] / w).round().clamp(0, 255),
        (bucketB[idx] / w).round().clamp(0, 255),
      );
    }

    final domHsl = HSLColor.fromColor(avgColor(primaryIdx));
    final secHsl = HSLColor.fromColor(avgColor(secondaryIdx));

    // Clamp saturation & derive Figma-grade dark base, deep tone, light glow, and bright accent.
    final clampedDomSat = domHsl.saturation.clamp(0.28, 0.72);
    final clampedSecSat = secHsl.saturation.clamp(0.45, 0.85);

    final base = HSLColor.fromAHSL(
      1.0,
      domHsl.hue,
      (clampedDomSat * 0.55).clamp(0.18, 0.48),
      0.075,
    ).toColor();

    final deepTone = HSLColor.fromAHSL(
      1.0,
      domHsl.hue,
      (clampedDomSat * 0.85).clamp(0.26, 0.68),
      0.20,
    ).toColor();

    final light = HSLColor.fromAHSL(
      1.0,
      domHsl.hue,
      (clampedDomSat * 1.05).clamp(0.35, 0.78),
      0.42,
    ).toColor();

    var accent = HSLColor.fromAHSL(
      1.0,
      secondaryIdx != primaryIdx && bestSecondaryScore > bucketWeights[primaryIdx] * 0.25
          ? secHsl.hue
          : domHsl.hue,
      clampedSecSat,
      0.78,
    ).toColor();
    accent = ensureMinContrast(accent, base, 4.5);

    return CoverPalette(
      base: base,
      deepTone: deepTone,
      light: light,
      accent: accent,
      isFallback: false,
      coverKey: coverKey,
    );
  }

  /// Extracts a palette from encoded image bytes (PNG/JPEG/WebP), downscaling to 64x64.
  Future<CoverPalette> extractFromBytes(
    Uint8List encodedBytes, {
    required String coverKey,
  }) async {
    final cached = getCached(coverKey);
    if (cached != null) return cached;

    try {
      final codec = await ui.instantiateImageCodec(
        encodedBytes,
        targetWidth: 64,
        targetHeight: 64,
      );
      final frame = await codec.getNextFrame();
      final image = frame.image;
      try {
        final byteData = await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        );
        if (byteData == null) return CoverPalette.fallback;
        final rawBytes = byteData.buffer.asUint8List();
        final palette = kIsWeb
            ? extractFromRgba(rawBytes, coverKey: coverKey)
            : await compute(
                _extractRgbaInIsolate,
                (rgba: rawBytes, coverKey: coverKey),
              );
        _putCache(coverKey, palette);
        return palette;
      } finally {
        image.dispose();
        codec.dispose();
      }
    } catch (_) {
      return CoverPalette.fallback;
    }
  }

  /// Fetches and analyzes cover image bytes from an allowed HTTP/HTTPS URL.
  Future<CoverPalette> extractFromUrl(
    String? url, {
    required String coverKey,
  }) async {
    if (url == null || url.trim().isEmpty) {
      return CoverPalette.fallback;
    }
    final cached = getCached(coverKey);
    if (cached != null) return cached;

    final uri = Uri.tryParse(url);
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
      return CoverPalette.fallback;
    }

    try {
      final resp = await _httpClient
          .get(uri)
          .timeout(const Duration(seconds: 6));
      if (resp.statusCode != 200 || resp.bodyBytes.isEmpty) {
        return CoverPalette.fallback;
      }
      // Cap decoded artwork download at 4 MiB to protect memory.
      if (resp.bodyBytes.length > 4 * 1024 * 1024) {
        return CoverPalette.fallback;
      }
      return await extractFromBytes(resp.bodyBytes, coverKey: coverKey);
    } catch (_) {
      return CoverPalette.fallback;
    }
  }

  /// Pre-warms palette cache for the next track in queue without blocking UI.
  Future<void> prewarmUrl(String? url, {required String coverKey}) async {
    if (url == null || url.isEmpty || _cache.containsKey(coverKey)) return;
    await extractFromUrl(url, coverKey: coverKey);
  }

  void _putCache(String key, CoverPalette palette) {
    _cache.remove(key);
    _cache[key] = palette;
    while (_cache.length > maxCacheEntries) {
      _cache.remove(_cache.keys.first);
    }
  }

  void dispose() {
    _httpClient.close();
  }
}
