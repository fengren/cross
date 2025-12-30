/// AI 提供商枚举
enum AIProvider {
  openai,
  qwen, // 通义千问
  wenxin, // 文心一言
  zhipu, // 智谱AI
  custom, // 自定义
}

/// AI 配置
class AIConfig {
  final AIProvider provider;
  final String apiKey;
  final String baseUrl;
  final String modelName;
  final bool enabled;
  final Map<String, dynamic> additionalSettings;
  
  const AIConfig({
    required this.provider,
    required this.apiKey,
    required this.baseUrl,
    required this.modelName,
    this.enabled = false,
    this.additionalSettings = const {},
  });
  
  /// 默认配置
  static const AIConfig defaultConfig = AIConfig(
    provider: AIProvider.openai,
    apiKey: '',
    baseUrl: 'https://api.openai.com/v1',
    modelName: 'gpt-3.5-turbo',
    enabled: false,
  );
  
  Map<String, dynamic> toJson() {
    return {
      'provider': provider.name,
      'apiKey': apiKey,
      'baseUrl': baseUrl,
      'modelName': modelName,
      'enabled': enabled,
      'additionalSettings': additionalSettings,
    };
  }
  
  factory AIConfig.fromJson(Map<String, dynamic> json) {
    return AIConfig(
      provider: AIProvider.values.firstWhere(
        (p) => p.name == json['provider'],
        orElse: () => AIProvider.openai,
      ),
      apiKey: json['apiKey'] as String? ?? '',
      baseUrl: json['baseUrl'] as String? ?? 'https://api.openai.com/v1',
      modelName: json['modelName'] as String? ?? 'gpt-3.5-turbo',
      enabled: json['enabled'] as bool? ?? false,
      additionalSettings: json['additionalSettings'] as Map<String, dynamic>? ?? {},
    );
  }
  
  /// 复制并修改配置
  AIConfig copyWith({
    AIProvider? provider,
    String? apiKey,
    String? baseUrl,
    String? modelName,
    bool? enabled,
    Map<String, dynamic>? additionalSettings,
  }) {
    return AIConfig(
      provider: provider ?? this.provider,
      apiKey: apiKey ?? this.apiKey,
      baseUrl: baseUrl ?? this.baseUrl,
      modelName: modelName ?? this.modelName,
      enabled: enabled ?? this.enabled,
      additionalSettings: additionalSettings ?? this.additionalSettings,
    );
  }
  
  /// 验证配置是否有效
  bool get isValid {
    if (!enabled) return true;
    return apiKey.isNotEmpty && baseUrl.isNotEmpty && modelName.isNotEmpty;
  }
  
  /// 获取提供商显示名称
  String get providerDisplayName {
    switch (provider) {
      case AIProvider.openai:
        return 'OpenAI';
      case AIProvider.qwen:
        return '通义千问';
      case AIProvider.wenxin:
        return '文心一言';
      case AIProvider.zhipu:
        return '智谱AI';
      case AIProvider.custom:
        return '自定义';
    }
  }
  
  /// 获取默认模型名称
  static String getDefaultModelName(AIProvider provider) {
    switch (provider) {
      case AIProvider.openai:
        return 'gpt-3.5-turbo';
      case AIProvider.qwen:
        return 'qwen-turbo';
      case AIProvider.wenxin:
        return 'ernie-bot-turbo';
      case AIProvider.zhipu:
        return 'glm-4';
      case AIProvider.custom:
        return 'custom-model';
    }
  }
  
  /// 获取默认服务地址
  static String getDefaultBaseUrl(AIProvider provider) {
    switch (provider) {
      case AIProvider.openai:
        return 'https://api.openai.com/v1';
      case AIProvider.qwen:
        return 'https://dashscope.aliyuncs.com/api/v1';
      case AIProvider.wenxin:
        return 'https://aip.baidubce.com/rpc/2.0/ai_custom/v1/wenxinworkshop';
      case AIProvider.zhipu:
        return 'https://open.bigmodel.cn/api/paas/v4';
      case AIProvider.custom:
        return 'https://api.openai.com/v1';
    }
  }
}
