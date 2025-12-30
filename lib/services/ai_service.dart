import 'dart:async';
import '../models/ai_provider.dart';
import '../models/shared_content.dart';
import 'ai_providers/base_ai_provider.dart';
import 'ai_providers/openai_provider.dart';
import 'ai_providers/qwen_provider.dart';
import 'ai_providers/wenxin_provider.dart';
import 'ai_providers/zhipu_provider.dart';
import 'ai_providers/custom_provider.dart';

/// AI 服务
class AIService {
  static const String _tag = 'AIService';
  
  /// 创建AI提供商实例
  static BaseAIProvider _createProvider(AIConfig config) {
    switch (config.provider) {
      case AIProvider.openai:
        return OpenAIProvider(config);
      case AIProvider.qwen:
        return QwenProvider(config);
      case AIProvider.wenxin:
        return WenxinProvider(config);
      case AIProvider.zhipu:
        return ZhipuProvider(config);
      case AIProvider.custom:
        return CustomProvider(config);
    }
  }
  
  /// 流式处理分享内容
  static Stream<String> processContentStream({
    required SharedContent content,
    required String prompt,
    required AIConfig aiConfig,
  }) async* {
    try {
      print('$_tag: 开始流式处理内容，提供商: ${aiConfig.providerDisplayName}');
      print('$_tag: AI配置状态 - enabled: ${aiConfig.enabled}, apiKey: ${aiConfig.apiKey.isNotEmpty ? "已设置" : "未设置"}, baseUrl: ${aiConfig.baseUrl}');
      
      if (!aiConfig.enabled) {
        throw Exception('AI功能未启用');
      }
      
      if (!aiConfig.isValid) {
        throw Exception('AI配置无效：请检查API Key、服务地址和模型名称');
      }
      
      final requestContent = _buildRequestContent(content, prompt);
      final provider = _createProvider(aiConfig);
      
      yield* provider.generateContentStream(requestContent);
    } catch (e) {
      print('$_tag: 流式处理内容失败: $e');
      rethrow;
    }
  }
  
  /// 处理分享内容（非流式）
  static Future<String> processContent({
    required SharedContent content,
    required String prompt,
    required AIConfig aiConfig,
  }) async {
    try {
      print('$_tag: 开始处理内容，提供商: ${aiConfig.providerDisplayName}');
      print('$_tag: AI配置状态 - enabled: ${aiConfig.enabled}, apiKey: ${aiConfig.apiKey.isNotEmpty ? "已设置" : "未设置"}, baseUrl: ${aiConfig.baseUrl}');
      
      if (!aiConfig.enabled) {
        throw Exception('AI功能未启用');
      }
      
      if (!aiConfig.isValid) {
        throw Exception('AI配置无效：请检查API Key、服务地址和模型名称');
      }
      
      final requestContent = _buildRequestContent(content, prompt);
      final provider = _createProvider(aiConfig);
      
      return await provider.generateContent(requestContent);
    } catch (e) {
      print('$_tag: 处理内容失败: $e');
      rethrow;
    }
  }
  
  /// 重新生成内容
  static Future<String> regenerateContent({
    required SharedContent content,
    required String prompt,
    required AIConfig aiConfig,
  }) async {
    return await processContent(
      content: content,
      prompt: prompt,
      aiConfig: aiConfig,
    );
  }
  
  /// 重新生成内容（流式）
  static Stream<String> regenerateContentStream({
    required SharedContent content,
    required String prompt,
    required AIConfig aiConfig,
  }) async* {
    yield* processContentStream(
      content: content,
      prompt: prompt,
      aiConfig: aiConfig,
    );
  }
  
  /// 构建请求内容
  static String _buildRequestContent(SharedContent content, String prompt) {
    String contentText = content.text ?? '';
    
    // 如果有图片，添加图片描述
    if (content.images.isNotEmpty) {
      contentText += '\n\n[包含 ${content.images.length} 张图片]';
    }
    
    // 替换提示词中的占位符
    return prompt.replaceAll('{content}', contentText);
  }
}
