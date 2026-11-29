import 'dart:convert';
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import '../../nutrition/models/nutrition_models.dart';
import '../models/barcode_product_models.dart';
export '../models/barcode_product_models.dart' show BarcodeProduct;

class BarcodeLookupFailure implements Exception {
  const BarcodeLookupFailure(this.message);
  final String message;
}

/// Service tra cứu thông tin sản phẩm từ barcode & tìm kiếm trực tuyến đa tầng:
/// 0. Kho Thực phẩm HealthMate trực tiếp trên Firestore (`food_catalog` theo `barcode`)
/// 1. Kho mã vạch Việt Nam offline (`assets/nutrition/vn-barcodes.json` — 455+ mã 893* kèm ảnh)
/// 2. Open Food Facts v2 (`?product_type=all`) + chuẩn hóa EAN-13/UPC-A + quy đổi `_serving`
/// 3. Open Food Facts Search-a-licious ElasticSearch API (7.800+ mã 893* & 3,5 triệu mã toàn cầu)
/// 4. Open Products Facts v2 + UPCitemdb fallback (tên & ảnh sản phẩm)
class BarcodeProductService {
  static const _vnBarcodesAsset = 'assets/nutrition/vn-barcodes.json';
  static const _openFoodFactsBaseUrl = 'https://world.openfoodfacts.org/api/v2';
  static const _openProductsFactsBaseUrl =
      'https://world.openproductsfacts.org/api/v2';
  static const _searchALiciousUrl = 'https://search.openfoodfacts.org/search';
  static const _upcItemDbBaseUrl =
      'https://api.upcitemdb.com/prod/trial/lookup';
  static const _openFoodFactsSearchUrl =
      'https://world.openfoodfacts.org/cgi/search.pl';
  static const _userAgent = 'HealthMate/1.0 (Android; nutrition tracker)';
  static const _searchFields =
      'code,product_name,product_name_vi,product_name_en,generic_name_vi,generic_name,brands,image_front_small_url,image_front_url,image_url,nutriments,serving_quantity,serving_quantity_unit';

  final http.Client _client;
  final Future<String> Function(String) _assetLoader;
  final Future<BarcodeProduct?> Function(String barcode)? catalogLookup;
  final Map<String, List<BarcodeProduct>> _searchCache = {};
  Map<String, BarcodeProduct>? _vnCatalog;

  BarcodeProductService({
    http.Client? client,
    Future<String> Function(String)? assetLoader,
    this.catalogLookup,
  }) : _client = client ?? http.Client(),
       _assetLoader = assetLoader ?? rootBundle.loadString;

  Future<Map<String, BarcodeProduct>> _loadVnCatalog() async {
    final existing = _vnCatalog;
    if (existing != null) return existing;

    final catalog = <String, BarcodeProduct>{};
    try {
      final raw = await _assetLoader(_vnBarcodesAsset);
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        for (final entry in decoded) {
          if (entry is! Map) continue;
          final product = _parseVnCatalogEntry(
            Map<String, dynamic>.from(entry),
          );
          if (product != null) {
            catalog[product.barcode] = product;
          }
        }
      }
    } catch (_) {
      // Gracefully degrade if asset bundle is unavailable (e.g. pure Dart tests).
    }
    _vnCatalog = catalog;
    return catalog;
  }

  BarcodeProduct? _parseVnCatalogEntry(Map<String, dynamic> entry) {
    final barcode = (entry['barcode']?.toString() ?? '').trim();
    final name = (entry['name']?.toString() ?? '').trim();
    if (barcode.isEmpty || name.isEmpty) return null;

    double? numOrNull(Object? v) => v is num ? v.toDouble() : null;
    final kcal = numOrNull(entry['kcal']);
    if (kcal == null) return null;

    final protein = numOrNull(entry['proteinG']);
    final carbs = numOrNull(entry['carbsG']);
    final fat = numOrNull(entry['fatG']);
    final fiber = numOrNull(entry['fiberG']);
    final servingMl = numOrNull(entry['servingMl']);
    final servingG = numOrNull(entry['servingG']);

    final extras = <String, double>{};
    final sugar = numOrNull(entry['sugarG']);
    if (sugar != null) extras['sugar'] = sugar;
    final saturatedFat = numOrNull(entry['saturatedFatG']);
    if (saturatedFat != null) extras['saturatedFat'] = saturatedFat;
    final sodium = numOrNull(entry['sodiumMg']);
    if (sodium != null) extras['sodium'] = sodium;
    final calcium = numOrNull(entry['calciumMg']);
    if (calcium != null) extras['calcium'] = calcium;
    final iron = numOrNull(entry['ironMg']);
    if (iron != null) extras['iron'] = iron;
    final vitaminC = numOrNull(entry['vitaminCMg']);
    if (vitaminC != null) extras['vitaminC'] = vitaminC;

    final brand = (entry['brand']?.toString() ?? '').trim();
    final imageUrl = (entry['imageUrl']?.toString() ?? '').trim();

    return BarcodeProduct(
      barcode: barcode,
      name: name,
      brand: brand.isNotEmpty ? brand : null,
      imageUrl: imageUrl.isNotEmpty ? imageUrl : null,
      nutrition: NutritionTotals(
        kcal: kcal,
        proteinG: protein ?? 0,
        carbsG: carbs ?? 0,
        fatG: fat ?? 0,
        proteinKnown: protein != null,
        carbsKnown: carbs != null,
        fatKnown: fat != null,
        fiberG: fiber ?? 0,
        fiberKnown: fiber != null,
        extraNutrients: extras,
      ),
      servingSizeG: servingG,
      servingSizeMl: servingMl,
      basis: servingMl != null
          ? BarcodeNutritionBasis.per100ml
          : BarcodeNutritionBasis.per100g,
      source: 'HealthMate VN',
    );
  }

  /// Tra cứu sản phẩm từ barcode theo 4 tầng (offline VN → OFF → OPF → UPCitemdb).
  /// Returns null nếu không tìm thấy ở tất cả các nguồn.
  Future<BarcodeProduct?> lookupBarcode(String barcode) async {
    final normalized = barcode.trim().replaceAll(RegExp(r'\s+'), '');
    if (normalized.isEmpty) return null;

    final candidates = <String>[
      normalized,
      if (normalized.length == 12) '0$normalized',
      if (normalized.length == 13 && normalized.startsWith('0'))
        normalized.substring(1),
    ];

    // Layer 0: Live HealthMate Firestore food_catalog lookup (giống mục Thực phẩm)
    final liveLookup = catalogLookup;
    if (liveLookup != null) {
      for (final code in candidates) {
        try {
          final liveCatalogHit = await liveLookup(code);
          if (liveCatalogHit != null) return liveCatalogHit;
        } catch (_) {
          // Non-fatal: fall through to local & public APIs.
        }
      }
    }

    // Layer 1: Instant offline lookup in bundled Vietnamese packaged-food barcodes
    final vnCatalog = await _loadVnCatalog();
    for (final code in candidates) {
      final local = vnCatalog[code];
      if (local != null) {
        if (local.imageUrl != null && local.imageUrl!.isNotEmpty) {
          return local;
        }
        final enriched = await _enrichImageIfMissing(local);
        vnCatalog[code] = enriched;
        return enriched;
      }
    }

    try {
      // Layer 2: Open Food Facts v2 (?product_type=all)
      for (final code in candidates) {
        final product = await _queryOpenFoodFacts(
          code,
          baseUrl: _openFoodFactsBaseUrl,
          sourceLabel: 'Open Food Facts',
          includeAllProductTypes: true,
        );
        if (product != null) return product;
      }

      // Layer 3: Open Products Facts v2 fallback
      final opf = await _queryOpenFoodFacts(
        normalized,
        baseUrl: _openProductsFactsBaseUrl,
        sourceLabel: 'Open Products Facts',
      );
      if (opf != null) return opf;
    } on BarcodeLookupFailure {
      rethrow;
    } on FormatException {
      throw const BarcodeLookupFailure(
        'Dữ liệu dinh dưỡng không hợp lệ. Hãy kiểm tra và nhập theo nhãn sản phẩm.',
      );
    } catch (_) {
      // Try Search-a-licious live API before failing (resilient when OFF v2 has 503/timeout)
      final elastic = await _querySearchALicious(normalized);
      if (elastic != null) return elastic;
      throw const BarcodeLookupFailure(
        'Chưa tra cứu được sản phẩm. Kiểm tra mạng rồi thử lại hoặc nhập thủ công.',
      );
    }

    // Layer 4: Live Search-a-licious ElasticSearch API (7,800+ VN 893* & 3.5M global)
    final elastic = await _querySearchALicious(normalized);
    if (elastic != null) return elastic;

    // Layer 5: Best-effort UPCitemdb lookup (name/brand/image only, silent on failure)
    return _queryUpcItemDb(normalized);
  }

  Future<BarcodeProduct?> _querySearchALicious(String barcode) async {
    if (!RegExp(r'^\d{8,14}$').hasMatch(barcode)) return null;
    try {
      final uri = Uri.parse(_searchALiciousUrl).replace(
        queryParameters: {'q': 'code:$barcode', 'page_size': '1'},
      );
      final response = await _client
          .get(uri, headers: const {'User-Agent': _userAgent})
          .timeout(const Duration(seconds: 5));
      if (response.statusCode != 200) return null;
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! Map<String, dynamic>) return null;
      final hits = decoded['hits'];
      if (hits is! List || hits.isEmpty || hits.first is! Map) return null;
      final hit = Map<String, dynamic>.from(hits.first as Map);
      return _parseSearchALiciousHit(hit, fallbackBarcode: barcode);
    } catch (_) {
      return null;
    }
  }

  BarcodeProduct? _parseSearchALiciousHit(
    Map<String, dynamic> hit, {
    required String fallbackBarcode,
  }) {
    String? firstNonEmpty(List<Object?> list) {
      for (final v in list) {
        if (v is String && v.trim().isNotEmpty) return v.trim();
      }
      return null;
    }

    final name = firstNonEmpty([
      hit['product_name_vi'],
      hit['product_name'],
      hit['product_name_en'],
      hit['product_name_fr'],
    ]);
    if (name == null) return null;

    String? brand;
    final rawBrands = hit['brands'];
    if (rawBrands is String && rawBrands.trim().isNotEmpty) {
      brand = rawBrands.split(',').first.replaceFirst(RegExp(r'^[a-z]{2}:'), '').trim();
    } else if (rawBrands is List && rawBrands.isNotEmpty) {
      brand = rawBrands.first
          .toString()
          .replaceFirst(RegExp(r'^[a-z]{2}:'), '')
          .trim();
    }

    final imageUrl = firstNonEmpty([
      hit['image_front_url'],
      hit['image_front_small_url'],
      hit['image_url'],
    ]);

    NutritionTotals? nutrition;
    final nutriData = hit['nutriscore_data'];
    if (nutriData is Map && nutriData['components'] is Map) {
      final comps = nutriData['components'] as Map;
      final all = <Map<String, dynamic>>[];
      for (final key in const ['negative', 'positive']) {
        final list = comps[key];
        if (list is List) {
          for (final item in list) {
            if (item is Map) all.add(Map<String, dynamic>.from(item));
          }
        }
      }
      double? byId(String id) {
        for (final c in all) {
          if (c['id'] == id && c['value'] is num) {
            return (c['value'] as num).toDouble();
          }
        }
        return null;
      }

      String? unitById(String id) {
        for (final c in all) {
          if (c['id'] == id && c['unit'] is String) return c['unit'] as String;
        }
        return null;
      }

      final energy = byId('energy');
      if (energy != null && energy >= 0) {
        final kcal = unitById('energy') == 'kcal' ? energy : energy / 4.184;
        if (kcal.isFinite && kcal >= 0 && kcal <= 1000) {
          final protein = byId('proteins');
          final fiber = byId('fiber');
          final sugar = byId('sugars');
          final satFat = byId('saturated_fat');
          final salt = byId('salt');
          final extras = <String, double>{};
          if (sugar != null && sugar >= 0 && sugar <= 100) {
            extras['sugar'] = sugar;
          }
          if (satFat != null && satFat >= 0 && satFat <= 100) {
            extras['saturatedFat'] = satFat;
          }
          if (salt != null && salt >= 0 && salt <= 50) {
            extras['sodium'] = salt * 400;
          }
          nutrition = NutritionTotals(
            kcal: kcal,
            proteinG: protein != null && protein >= 0 && protein <= 100
                ? protein
                : 0,
            proteinKnown: protein != null && protein >= 0 && protein <= 100,
            carbsG: 0,
            carbsKnown: false,
            fatG: 0,
            fatKnown: false,
            fiberG: fiber != null && fiber >= 0 && fiber <= 100 ? fiber : 0,
            fiberKnown: fiber != null && fiber >= 0 && fiber <= 100,
            extraNutrients: extras,
          );
        }
      }
    }

    final sq = hit['serving_quantity'] is num
        ? (hit['serving_quantity'] as num).toDouble()
        : null;
    final unit = (hit['serving_quantity_unit']?.toString() ?? '')
        .toLowerCase()
        .trim();
    final validSq = sq != null && sq > 0 && sq <= 2000 ? sq : null;

    return BarcodeProduct(
      barcode: fallbackBarcode,
      name: name,
      brand: brand != null && brand.isNotEmpty ? brand : null,
      imageUrl: imageUrl,
      nutrition: nutrition,
      servingSizeG: unit == 'g' ? validSq : null,
      servingSizeMl: unit == 'ml' ? validSq : null,
      basis: BarcodeNutritionBasis.unconfirmed,
      source: 'Open Food Facts',
    );
  }

  Future<BarcodeProduct> _enrichImageIfMissing(BarcodeProduct local) async {
    try {
      final uri = Uri.parse(
        '$_openFoodFactsBaseUrl/product/${local.barcode}?product_type=all&fields=image_front_url,image_front_small_url,image_url',
      );
      final response = await _client
          .get(uri, headers: const {'User-Agent': _userAgent})
          .timeout(const Duration(milliseconds: 2500));
      if (response.statusCode != 200) return local;
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (data is! Map<String, dynamic> || data['status'] != 1) return local;
      final product = data['product'];
      if (product is! Map<String, dynamic>) return local;
      for (final key in const [
        'image_front_url',
        'image_front_small_url',
        'image_url',
      ]) {
        final raw = product[key];
        if (raw is String &&
            (raw.startsWith('http://') || raw.startsWith('https://'))) {
          return BarcodeProduct(
            barcode: local.barcode,
            name: local.name,
            brand: local.brand,
            imageUrl: raw.trim(),
            nutrition: local.nutrition,
            servingSizeG: local.servingSizeG,
            servingSizeMl: local.servingSizeMl,
            basis: local.basis,
            source: local.source,
          );
        }
      }
    } catch (_) {
      // Offline or timeout — return local entry immediately.
    }
    return local;
  }

  Future<BarcodeProduct?> _queryUpcItemDb(String barcode) async {
    if (!RegExp(r'^\d{8,14}$').hasMatch(barcode)) return null;
    try {
      final uri = Uri.parse(
        _upcItemDbBaseUrl,
      ).replace(queryParameters: {'upc': barcode});
      final response = await _client
          .get(uri, headers: const {'User-Agent': _userAgent})
          .timeout(const Duration(seconds: 4));
      if (response.statusCode != 200) return null;
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! Map<String, dynamic>) return null;
      final items = decoded['items'];
      if (items is! List || items.isEmpty || items.first is! Map) return null;
      final item = Map<String, dynamic>.from(items.first as Map);
      final title = (item['title']?.toString() ?? '').trim();
      if (title.isEmpty) return null;
      final brand = (item['brand']?.toString() ?? '').trim();
      String? imageUrl;
      final images = item['images'];
      if (images is List && images.isNotEmpty && images.first is String) {
        final first = (images.first as String).trim();
        if (first.startsWith('http://') || first.startsWith('https://')) {
          imageUrl = first;
        }
      }
      return BarcodeProduct(
        barcode: barcode,
        name: title,
        brand: brand.isNotEmpty ? brand : null,
        imageUrl: imageUrl,
        basis: BarcodeNutritionBasis.unconfirmed,
        source: 'UPCitemdb',
      );
    } catch (_) {
      return null;
    }
  }

  /// Tìm kiếm sản phẩm đóng gói trực tuyến qua Open Food Facts (ưu tiên thị trường Việt Nam).
  /// Chỉ trả về các sản phẩm có giá trị dinh dưỡng hợp lệ. Trả về [] nếu mất mạng hoặc lỗi.
  Future<List<BarcodeProduct>> searchProducts(
    String query, {
    int limit = 20,
  }) async {
    final trimmed = query.trim();
    if (trimmed.length < 2) return const [];
    final cacheKey = trimmed.toLowerCase();
    final cached = _searchCache[cacheKey];
    if (cached != null) return cached.take(limit).toList(growable: false);

    final results = <BarcodeProduct>[];
    final seenCodes = <String>{};

    Future<void> fetchAndMerge({required bool vietnamOnly}) async {
      final params = <String, String>{
        'search_terms': trimmed,
        'search_simple': '1',
        'action': 'process',
        'json': '1',
        'page_size': '${limit.clamp(10, 30)}',
        'fields': _searchFields,
        if (vietnamOnly) 'countries_tags_en': 'vietnam',
      };
      final uri = Uri.parse(
        _openFoodFactsSearchUrl,
      ).replace(queryParameters: params);
      final response = await _client
          .get(uri, headers: const {'User-Agent': _userAgent})
          .timeout(const Duration(seconds: 8));
      if (response.statusCode != 200) return;
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! Map<String, dynamic>) return;
      final rawList = decoded['products'];
      if (rawList is! List) return;
      for (final entry in rawList) {
        if (results.length >= limit) break;
        if (entry is! Map) continue;
        try {
          final parsed = _parseOpenFoodFactsProduct(
            Map<String, dynamic>.from(entry),
          );
          if (parsed == null || parsed.nutrition == null) continue;
          if (!seenCodes.add(parsed.barcode)) continue;
          results.add(parsed);
        } on FormatException {
          // Skip individual malformed rows so valid products still appear.
          continue;
        } catch (_) {
          continue;
        }
      }
    }

    try {
      await fetchAndMerge(vietnamOnly: true);
      if (results.length < 6) {
        await fetchAndMerge(vietnamOnly: false);
      }
      if (results.isEmpty) {
        final uri = Uri.parse(_searchALiciousUrl).replace(
          queryParameters: {
            'q': trimmed,
            'page_size': '${limit.clamp(10, 25)}',
          },
        );
        final response = await _client
            .get(uri, headers: const {'User-Agent': _userAgent})
            .timeout(const Duration(seconds: 6));
        if (response.statusCode == 200) {
          final decoded = jsonDecode(utf8.decode(response.bodyBytes));
          if (decoded is Map<String, dynamic> && decoded['hits'] is List) {
            for (final h in decoded['hits'] as List) {
              if (results.length >= limit) break;
              if (h is! Map) continue;
              final map = Map<String, dynamic>.from(h);
              final code = (map['code']?.toString() ?? '').trim();
              if (code.isEmpty || !seenCodes.add(code)) continue;
              final parsed = _parseSearchALiciousHit(
                map,
                fallbackBarcode: code,
              );
              if (parsed != null && parsed.nutrition != null) {
                results.add(parsed);
              }
            }
          }
        }
      }
    } catch (_) {
      // Offline / timeout degrades silently; offline catalog stays unaffected.
    }

    if (results.isNotEmpty) {
      if (_searchCache.length >= 30) {
        _searchCache.remove(_searchCache.keys.first);
      }
      _searchCache[cacheKey] = List<BarcodeProduct>.unmodifiable(results);
    }
    return results;
  }

  Future<BarcodeProduct?> _queryOpenFoodFacts(
    String barcode, {
    String baseUrl = _openFoodFactsBaseUrl,
    String sourceLabel = 'Open Food Facts',
    bool includeAllProductTypes = false,
  }) async {
    final suffix = includeAllProductTypes ? '?product_type=all' : '';
    final url = Uri.parse('$baseUrl/product/$barcode$suffix');

    final response = await _client
        .get(url, headers: const {'User-Agent': _userAgent})
        .timeout(const Duration(seconds: 10));

    if (response.statusCode == 404) return null;
    if (response.statusCode == 429) {
      throw const BarcodeLookupFailure(
        'Đã chạm giới hạn tra cứu. Hãy thử lại sau.',
      );
    }
    if (response.statusCode != 200) {
      throw const BarcodeLookupFailure(
        'Dịch vụ tra cứu đang lỗi. Hãy thử lại sau.',
      );
    }

    final data =
        jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;

    // status = 1 có nghĩa là tìm thấy sản phẩm
    if (data['status'] != 1) return null;

    final product = data['product'] as Map<String, dynamic>?;
    if (product == null) return null;

    return _parseOpenFoodFactsProduct(
      product,
      fallbackBarcode: barcode,
      sourceLabel: sourceLabel,
    );
  }

  BarcodeProduct? _parseOpenFoodFactsProduct(
    Map<String, dynamic> product, {
    String? fallbackBarcode,
    String sourceLabel = 'Open Food Facts',
  }) {
    final code = (fallbackBarcode ?? product['code']?.toString() ?? '').trim();
    if (code.isEmpty) return null;

    // Prefer Vietnamese name, then default, English, or generic name
    String? firstNonEmpty(List<Object?> candidates) {
      for (final c in candidates) {
        if (c is String && c.trim().isNotEmpty) return c.trim();
      }
      return null;
    }

    final name = firstNonEmpty([
      product['product_name_vi'],
      product['product_name'],
      product['product_name_en'],
      product['generic_name_vi'],
      product['generic_name'],
    ]);
    if (name == null || name.isEmpty) return null;

    final brand = (product['brands'] as String?)?.trim();
    final imageUrl = firstNonEmpty([
      product['image_front_url'],
      product['image_front_small_url'],
      product['image_url'],
    ]);

    // Parse serving size first so _serving-only products can be scaled to 100g/100ml
    final serving = _parseDouble(product['serving_quantity']);
    final unit = product['serving_quantity_unit'];
    final validServing = serving != null && serving > 0 && serving <= 2000
        ? serving
        : null;
    final servingScaleTo100 = validServing != null ? 100.0 / validServing : null;

    // OFF v2 uses `_100g` for both 100 g and 100 ml. If `_100g` is absent
    // (common on Vietnamese beverage cartons), scale `_serving` when serving_quantity is known.
    final nutriments = product['nutriments'] as Map<String, dynamic>?;
    NutritionTotals? nutrition;

    double? readScaledNutrient(String baseKey, double maxPer100) {
      if (nutriments == null) return null;
      final direct = _nutrient(nutriments['${baseKey}_100g'], maxPer100);
      if (direct != null) return direct;
      if (servingScaleTo100 != null) {
        final perServing = _nutrient(
          nutriments['${baseKey}_serving'],
          maxPer100 * 5,
        );
        if (perServing != null) {
          final scaled = perServing * servingScaleTo100;
          if (scaled <= maxPer100) return scaled;
        }
      }
      return null;
    }

    if (nutriments != null) {
      // Try energy-kcal first, then convert from kJ if needed (both _100g and _serving)
      double? kcal = readScaledNutrient('energy-kcal', 10000);
      if (kcal == null) {
        final kj = readScaledNutrient('energy', 41840);
        if (kj != null) {
          kcal = kj / 4.184; // Convert kJ to kcal
        }
      }

      final protein = readScaledNutrient('proteins', 1000);
      final carbs = readScaledNutrient('carbohydrates', 1000);
      final fat = readScaledNutrient('fat', 1000);
      final fiber = readScaledNutrient('fiber', 1000);

      if (kcal != null) {
        const fields = {
          'sugar': 'sugars',
          'saturatedFat': 'saturated-fat',
          'sodium': 'sodium',
          'potassium': 'potassium',
          'calcium': 'calcium',
          'iron': 'iron',
          'vitaminC': 'vitamin-c',
          'cholesterol': 'cholesterol',
        };
        final extras = <String, double>{};
        for (final field in fields.entries) {
          final value = readScaledNutrient(field.value, 1000);
          // OFF normalizes these nutrient masses to grams, including minerals.
          if (value != null) {
            final normalized =
                value *
                (['sugar', 'saturatedFat'].contains(field.key) ? 1 : 1000);
            extras[field.key] = normalized;
          }
        }
        nutrition = NutritionTotals(
          extraNutrients: extras,
          kcal: kcal,
          proteinG: protein ?? 0,
          carbsG: carbs ?? 0,
          fatG: fat ?? 0,
          proteinKnown: protein != null,
          carbsKnown: carbs != null,
          fatKnown: fat != null,
          fiberG: fiber ?? 0,
          fiberKnown: fiber != null,
        );
      }
    }

    final servingSizeG = unit == 'g' ? validServing : null;

    return BarcodeProduct(
      barcode: code,
      name: name,
      brand: brand != null && brand.isNotEmpty ? brand : null,
      imageUrl: imageUrl != null && imageUrl.isNotEmpty ? imageUrl : null,
      nutrition: nutrition,
      servingSizeG: servingSizeG,
      servingSizeMl: unit == 'ml' ? validServing : null,
      basis: BarcodeNutritionBasis.unconfirmed,
      source: sourceLabel,
    );
  }

  double? _parseDouble(dynamic value) {
    if (value == null) return null;
    final number = value is num
        ? value.toDouble()
        : value is String
        ? double.tryParse(value)
        : null;
    if (number == null || !number.isFinite) {
      throw const FormatException('Invalid product nutrition.');
    }
    return number;
  }

  double? _nutrient(dynamic value, double maximum) {
    final number = _parseDouble(value);
    if (number != null && (number < 0 || number > maximum)) {
      throw const FormatException('Invalid product nutrition.');
    }
    return number;
  }

  void dispose() {
    _client.close();
  }
}
