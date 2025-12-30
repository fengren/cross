import 'dart:convert';
import 'base_ai_provider.dart';

/// 通义千问提供商实现
class QwenProvider extends BaseAIProvider {
  QwenProvider(super.config);
  
  @override
  Uri buildRequestUrl() {
    return config.baseUrl.contains('/services/aigc/text-generation/generation')
        ? Uri.parse(config.baseUrl)
        : Uri.parse('${config.baseUrl}/services/aigc/text-generation/generation');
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
      'input': {
        'messages': [{'role': 'user', 'content': prompt}]
      },
      'parameters': {
        'stream': stream,
      },
    };
  }
  
  @override
  String? parseStreamChunk(String line) {
    if (!line.startsWith('data: ')) return null;
    if (line == 'data: [DONE]') return null;
    
    try {
      final data = jsonDecode(line.substring(6));
      return data['output']?['text'] as String?;
    } catch (_) {
      return null;
    }
  }
}
