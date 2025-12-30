import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import '../../models/ai_provider.dart';

/// AI提供商抽象基类
abstract class BaseAIProvider {
  final AIConfig config;
  
  BaseAIProvider(this.config);
  
  /// 流式生成内容（核心方法）
  Stream<String> generateContentStream(String prompt) async* {
    final client = http.Client();
    try {
      final request = http.Request('POST', buildRequestUrl())
        ..headers.addAll(buildHeaders())
        ..body = jsonEncode(buildRequestBody(prompt, stream: true));
      
      final response = await client.send(request);
      
      if (response.statusCode != 200) {
        throw Exception('HTTP ${response.statusCode}: ${response.reasonPhrase}');
      }
      
      await for (var chunk in response.stream
          .transform(utf8.decoder)
          .transform(LineSplitter())) {
        final content = parseStreamChunk(chunk);
        if (content != null && content.isNotEmpty) {
          yield content;
        }
      }
    } finally {
      client.close();
    }
  }
  
  /// 非流式生成（默认实现，收集所有流式内容）
  Future<String> generateContent(String prompt) async {
    final buffer = StringBuffer();
    await for (var chunk in generateContentStream(prompt)) {
      buffer.write(chunk);
    }
    return buffer.toString();
  }
  
  /// 构建请求URL（子类可重写）
  Uri buildRequestUrl();
  
  /// 构建请求头（子类可重写）
  Map<String, String> buildHeaders();
  
  /// 构建请求体（子类必须实现）
  Map<String, dynamic> buildRequestBody(String prompt, {bool stream = false});
  
  /// 解析流式响应（子类必须实现）
  String? parseStreamChunk(String line);
}
