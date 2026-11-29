import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../nutrition/models/nutrition_models.dart';
import '../models/barcode_product_models.dart';
export '../models/barcode_product_models.dart' show BarcodeProduct;

class BarcodeLookupFailure implements Exception {
  const BarcodeLookupFailure(this.message);
  final String message;
}

/// Service tra cứu thông tin sản phẩm từ barcode & tìm kiếm trực tuyến Open Food Facts
class BarcodeProductService {
  static const _openFoodFactsBaseUrl = 'https://world.openfoodfacts.org/api/v2';
  static const _openFoodFactsSearchUrl =
      'https://world.openfoodfacts.org/cgi/search.pl';
  static const _userAgent = 'HealthMate/1.0 (Android; nutrition tracker)';
  static const _searchFields =
      'code,product_name,product_name_vi,brands,image_front_small_url,image_front_url,image_url,nutriments,serving_quantity,serving_quantity_unit';

  final http.Client _client;
  final Map<String, List<BarcodeProduct>> _searchCache = {};

  BarcodeProductService({http.Client? client})
    : _client = client ?? http.Client();

  /// Tra cứu sản phẩm từ barcode
  /// Returns null nếu không tìm thấy
  Future<BarcodeProduct?> lookupBarcode(String barcode) async {
    try {
      final product = await _queryOpenFoodFacts(barcode);
      if (product != null) return product;
    } on BarcodeLookupFailure {
      rethrow;
    } on FormatException {
      throw const BarcodeLookupFailure(
        'Dữ liệu dinh dưỡng không hợp lệ. Hãy kiểm tra và nhập theo nhãn sản phẩm.',
      );
    } catch (_) {
      throw const BarcodeLookupFailure(
        'Chưa tra cứu được sản phẩm. Kiểm tra mạng rồi thử lại hoặc nhập thủ công.',
      );
    }

    return null;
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

  Future<BarcodeProduct?> _queryOpenFoodFacts(String barcode) async {
    final url = Uri.parse('$_openFoodFactsBaseUrl/product/$barcode');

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

    return _parseOpenFoodFactsProduct(product, fallbackBarcode: barcode);
  }

  BarcodeProduct? _parseOpenFoodFactsProduct(
    Map<String, dynamic> product, {
    String? fallbackBarcode,
  }) {
    final code = (fallbackBarcode ?? product['code']?.toString() ?? '').trim();
    if (code.isEmpty) return null;

    // Prefer Vietnamese name when present, fallback to default product_name
    final viName = (product['product_name_vi'] as String?)?.trim();
    final defaultName = (product['product_name'] as String?)?.trim();
    final name = (viName != null && viName.isNotEmpty) ? viName : defaultName;
    if (name == null || name.isEmpty) return null;

    final brand = (product['brands'] as String?)?.trim();
    final imageUrl =
        ((product['image_front_small_url'] as String?)?.trim().isNotEmpty ==
            true)
        ? (product['image_front_small_url'] as String).trim()
        : ((product['image_front_url'] as String?)?.trim().isNotEmpty == true)
        ? (product['image_front_url'] as String).trim()
        : (product['image_url'] as String?)?.trim();

    // OFF v2 uses `_100g` for both 100 g and 100 ml. The user confirms
    // the label basis; package/serving units do not prove the nutrition basis.
    final nutriments = product['nutriments'] as Map<String, dynamic>?;
    NutritionTotals? nutrition;

    if (nutriments != null) {
      // Try energy-kcal first, then convert from kJ if needed
      double? kcal = _nutrient(nutriments['energy-kcal_100g'], 10000);
      if (kcal == null) {
        final kj = _nutrient(nutriments['energy_100g'], 41840);
        if (kj != null) {
          kcal = kj / 4.184; // Convert kJ to kcal
        }
      }

      final protein = _nutrient(nutriments['proteins_100g'], 1000);
      final carbs = _nutrient(nutriments['carbohydrates_100g'], 1000);
      final fat = _nutrient(nutriments['fat_100g'], 1000);
      final fiber = _nutrient(nutriments['fiber_100g'], 1000);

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
          final value = _nutrient(nutriments['${field.value}_100g'], 1000);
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

    // Parse serving size
    final serving = _parseDouble(product['serving_quantity']);
    final unit = product['serving_quantity_unit'];
    final servingSizeG =
        unit == 'g' && serving != null && serving > 0 && serving <= 2000
        ? serving
        : null;

    return BarcodeProduct(
      barcode: code,
      name: name,
      brand: brand != null && brand.isNotEmpty ? brand : null,
      imageUrl: imageUrl != null && imageUrl.isNotEmpty ? imageUrl : null,
      nutrition: nutrition,
      servingSizeG: servingSizeG,
      servingSizeMl:
          unit == 'ml' && serving != null && serving > 0 && serving <= 2000
          ? serving
          : null,
      basis: BarcodeNutritionBasis.unconfirmed,
      source: 'Open Food Facts',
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
