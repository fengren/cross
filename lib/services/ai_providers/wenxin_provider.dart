import 'dart:convert';
import 'base_ai_provider.dart';

/// 文心一言提供商实现
class WenxinProvider extends BaseAIProvider {
  WenxinProvider(super.config);
  
  @override
  Uri buildRequestUrl() {
    return config.baseUrl.endsWith('/chat/completions')
        ? Uri.parse(config.baseUrl)
        : Uri.parse('${config.baseUrl}/chat/completions');
  }
  
  @override
  Map<String, String> buildHeaders() {
    return {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer ${config.apiKey}',
    };
  }
  
  @override
  Map<String, dynamic> buildRequestBody(String prompt, {bool stream = false}) {
    return {
      'model': config.modelName,
      'messages': [{'role': 'user', 'content': prompt}],
      'stream': stream,
    };
  }
  
  @override
  String? parseStreamChunk(String line) {
    if (!line.startsWith('data: ')) return null;
    if (line == 'data: [DONE]') return null;
    
    try {
      final data = jsonDecode(line.substring(6));
      return data['choices']?[0]?['delta']?['content'] as String?;
    } catch (_) {
      return null;
    }
  }
}
