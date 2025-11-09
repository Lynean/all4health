import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

// OpenAI configuration via environment variables
// These values are resolved at runtime. Do not hardcode API key or endpoint.
const String openAiApiKey = String.fromEnvironment('OPENAI_PROXY_API_KEY');
const String openAiEndpoint = String.fromEnvironment('OPENAI_PROXY_ENDPOINT');

/// OpenAI configuration helper
/// Resolution order:
/// - API key: ENV > SharedPreferences('openai_api_key')
/// - Endpoint: SharedPreferences('openai_endpoint') > ENV (only if looks like OpenAI) > default https://api.openai.com/v1
/// Rationale: some environments inject a proxy endpoint that may be blocked by CORS in web preview.
class OpenAIConfig {
  static const _prefsKey = 'openai_api_key';
  static const _prefsEndpoint = 'openai_endpoint';

  static Future<void> save({required String apiKey, String? endpoint}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKey, apiKey);
    if (endpoint != null && endpoint.trim().isNotEmpty) {
      await prefs.setString(_prefsEndpoint, endpoint.trim());
    }
  }

  static Future<void> clearStoredEndpoint() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefsEndpoint);
  }

  static Future<String?> storedApiKey() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_prefsKey);
  }

  static Future<String?> storedEndpoint() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_prefsEndpoint);
  }

  static Future<String> effectiveApiKey() async {
    if (openAiApiKey.isNotEmpty) return openAiApiKey;
    final stored = await storedApiKey();
    if (stored != null && stored.isNotEmpty) return stored;
    throw Exception('OpenAI configuration missing. Please set your OpenAI API key.');
  }

  static Future<String> effectiveEndpoint() async {
    // Prefer explicitly stored endpoint by the user
    final stored = await storedEndpoint();
    if (stored != null && stored.isNotEmpty) return stored;

    // If ENV endpoint is provided, use it as-is (may be a proxy provided by the host)
    if (openAiEndpoint.isNotEmpty) {
      return openAiEndpoint;
    }

    // Default to the official OpenAI endpoint
    return 'https://api.openai.com/v1';
  }
}

class OpenAIClient {
  OpenAIClient({http.Client? httpClient}) : _http = httpClient ?? http.Client();
  final http.Client _http;

  // Basic helper to call Chat Completions with json response_format
  Future<Map<String, dynamic>> _chatJson({
    required List<Map<String, dynamic>> messages,
    String model = 'gpt-4o-mini',
    double temperature = 0.2,
    Duration timeout = const Duration(seconds: 30),
  }) async {
    final apiKey = await OpenAIConfig.effectiveApiKey();
    final endpoint = await OpenAIConfig.effectiveEndpoint();
    // NOTE: do not start with '/' or Uri.resolve will drop path segments like '/v1'
    final uri = Uri.parse(endpoint).resolve('chat/completions');

    final body = jsonEncode({
      'model': model,
      'temperature': temperature,
      'response_format': {'type': 'json_object'},
      'messages': messages,
    });

    // Debug print so we can see the exact endpoint used in Dreamflow logs
    // Do not print the API key
    // ignore: avoid_print
    print('[OpenAI] POST ${uri.toString()}');

    http.Response resp;
    try {
      resp = await _http
          .post(
            uri,
            headers: {
              'Authorization': 'Bearer $apiKey',
              'Content-Type': 'application/json; charset=utf-8',
            },
            body: utf8.encode(body),
          )
          .timeout(timeout);
    } catch (e) {
      // Wrap common web errors (e.g., CORS/Failed to fetch) with clearer context
      throw Exception('Network error while calling ${uri.toString()}: $e');
    }

    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw Exception('OpenAI error ${resp.statusCode}: ${resp.body}');
    }

    // Decode as UTF-8 explicitly
    final decoded = jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>;
    final choices = decoded['choices'] as List<dynamic>?;
    if (choices == null || choices.isEmpty) {
      throw Exception('OpenAI: no choices returned');
    }
    final content = choices.first['message']?['content'];
    if (content is! String || content.trim().isEmpty) {
      throw Exception('OpenAI: empty content');
    }

    // Ensure valid JSON
    try {
      final obj = jsonDecode(content) as Map<String, dynamic>;
      return obj;
    } catch (e) {
      throw Exception('OpenAI returned malformed JSON: $e');
    }
  }

  Future<FoodNutritionEstimate> estimateFoodCalories(String description) async {
    final system = {
      'role': 'system',
      'content': 'You are a precise nutrition assistant. Output ONLY a JSON object matching the schema. Use common references (USDA/standard nutrition databases). If uncertain, provide best realistic estimate. Always include grams.'
    };
    final user = {
      'role': 'user',
      'content': [
        {
          'type': 'text',
          'text':
              'Estimate calories and macros for: "$description". Return JSON matching this exact schema: {"name": string, "serving": string, "grams": number, "calories_kcal": number, "protein_g": number, "carbs_g": number, "fat_g": number}. Use the portion implied by the description (e.g., 1 banana, 2 slices bread, 250 ml latte). Round to sensible whole numbers for kcal and 1 decimal for grams and macros.'
        }
      ]
    };

    final data = await _chatJson(messages: [system, user]);
    return FoodNutritionEstimate.fromMap(data);
  }
}

class FoodNutritionEstimate {
  final String name;
  final String serving; // human-readable, e.g., "1 medium banana"
  final double grams; // numeric grams for the serving
  final double caloriesKcal;
  final double proteinG;
  final double carbsG;
  final double fatG;

  FoodNutritionEstimate({
    required this.name,
    required this.serving,
    required this.grams,
    required this.caloriesKcal,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
  });

  factory FoodNutritionEstimate.fromMap(Map<String, dynamic> map) {
    double _toDouble(dynamic v) {
      if (v is num) return v.toDouble();
      return double.tryParse(v.toString()) ?? 0.0;
    }

    return FoodNutritionEstimate(
      name: (map['name'] ?? '').toString(),
      serving: (map['serving'] ?? '').toString(),
      grams: _toDouble(map['grams']),
      caloriesKcal: _toDouble(map['calories_kcal']),
      proteinG: _toDouble(map['protein_g']),
      carbsG: _toDouble(map['carbs_g']),
      fatG: _toDouble(map['fat_g']),
    );
  }
}
