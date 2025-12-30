import 'ai_provider.dart';

/// 集成服务配置
class IntegrationConfig {
  final String apiKey;
  final String baseUrl;
  final bool enabled;
  final bool requireReview;
  final String? databaseId; // Notion Database ID
  final Map<String, dynamic> additionalSettings;
  
  const IntegrationConfig({
    required this.apiKey,
    required this.baseUrl,
    required this.enabled,
    this.requireReview = true,
    this.databaseId,
    this.additionalSettings = const {},
  });
  
  factory IntegrationConfig.fromJson(Map<String, dynamic> json) {
    return IntegrationConfig(
      apiKey: json['apiKey'] as String? ?? '',
      baseUrl: json['baseUrl'] as String? ?? '',
      enabled: json['enabled'] as bool? ?? false,
      requireReview: json['requireReview'] as bool? ?? true,
      databaseId: json['databaseId'] as String?,
      additionalSettings: json['additionalSettings'] as Map<String, dynamic>? ?? {},
    );
  }
  
  Map<String, dynamic> toJson() {
    return {
      'apiKey': apiKey,
      'baseUrl': baseUrl,
      'enabled': enabled,
      'requireReview': requireReview,
      'databaseId': databaseId,
      'additionalSettings': additionalSettings,
    };
  }
  
  IntegrationConfig copyWith({
    String? apiKey,
    String? baseUrl,
    bool? enabled,
    bool? requireReview,
    String? databaseId,
    Map<String, dynamic>? additionalSettings,
  }) {
    return IntegrationConfig(
      apiKey: apiKey ?? this.apiKey,
      baseUrl: baseUrl ?? this.baseUrl,
      enabled: enabled ?? this.enabled,
      requireReview: requireReview ?? this.requireReview,
      databaseId: databaseId ?? this.databaseId,
      additionalSettings: additionalSettings ?? this.additionalSettings,
    );
  }
  
  bool get isValid {
    if (!enabled) return true;

    // Jira 特殊验证 - 只需要 Bearer Token，项目配置在连接测试后设置
    if (baseUrl.contains('atlassian.net') || baseUrl.contains('jira') || baseUrl.contains('pipedream') || baseUrl.contains('192.168')) {
      return baseUrl.isNotEmpty &&
             additionalSettings['bearerToken']?.isNotEmpty == true;
    }

    // 其他集成的基础验证
    if (apiKey.isEmpty || baseUrl.isEmpty) return false;

    return true;
  }
}

/// 应用配置模型
class AppConfig {
  final AIConfig aiConfig;
  final IntegrationConfig notionConfig;
  final IntegrationConfig jiraConfig;
  final IntegrationConfig slackConfig;
  final IntegrationConfig trelloConfig;
  
  const AppConfig({
    required this.aiConfig,
    required this.notionConfig,
    required this.jiraConfig,
    required this.slackConfig,
    required this.trelloConfig,
  });
  
  /// 默认配置
  static const AppConfig defaultConfig = AppConfig(
    aiConfig: AIConfig.defaultConfig,
    notionConfig: IntegrationConfig(
      apiKey: '',
      baseUrl: 'https://api.notion.com/v1',
      enabled: false,
    ),
    jiraConfig: IntegrationConfig(
      apiKey: '', // 这里存储 Bearer Token
      baseUrl: 'https://your-domain.atlassian.net',
      enabled: false,
      additionalSettings: {
        'bearerToken': '', // Bearer Token 存储在 additionalSettings 中
        'projectKey': '',
        'projectName': '',
        'issueType': 'Task',
        'availableProjects': [],
      },
    ),
    slackConfig: IntegrationConfig(
      apiKey: '',
      baseUrl: 'https://slack.com/api',
      enabled: false,
    ),
    trelloConfig: IntegrationConfig(
      apiKey: '',
      baseUrl: 'https://api.trello.com/1',
      enabled: false,
    ),
  );
  
  /// 从JSON创建配置
  factory AppConfig.fromJson(Map<String, dynamic> json) {
    return AppConfig(
      aiConfig: AIConfig.fromJson(json['aiConfig'] as Map<String, dynamic>? ?? {}),
      notionConfig: IntegrationConfig.fromJson(json['notionConfig'] as Map<String, dynamic>? ?? {}),
      jiraConfig: IntegrationConfig.fromJson(json['jiraConfig'] as Map<String, dynamic>? ?? {}),
      slackConfig: IntegrationConfig.fromJson(json['slackConfig'] as Map<String, dynamic>? ?? {}),
      trelloConfig: IntegrationConfig.fromJson(json['trelloConfig'] as Map<String, dynamic>? ?? {}),
    );
  }
  
  /// 转换为JSON
  Map<String, dynamic> toJson() {
    return {
      'aiConfig': aiConfig.toJson(),
      'notionConfig': notionConfig.toJson(),
      'jiraConfig': jiraConfig.toJson(),
      'slackConfig': slackConfig.toJson(),
      'trelloConfig': trelloConfig.toJson(),
    };
  }
  
  /// 复制并修改配置
  AppConfig copyWith({
    AIConfig? aiConfig,
    IntegrationConfig? notionConfig,
    IntegrationConfig? jiraConfig,
    IntegrationConfig? slackConfig,
    IntegrationConfig? trelloConfig,
  }) {
    return AppConfig(
      aiConfig: aiConfig ?? this.aiConfig,
      notionConfig: notionConfig ?? this.notionConfig,
      jiraConfig: jiraConfig ?? this.jiraConfig,
      slackConfig: slackConfig ?? this.slackConfig,
      trelloConfig: trelloConfig ?? this.trelloConfig,
    );
  }
  
  /// 验证配置是否有效
  bool get isValid {
    return aiConfig.isValid;
  }
  
  /// 获取配置摘要
  String get summary {
    if (!aiConfig.enabled) return 'AI 功能已禁用';
    if (!aiConfig.isValid) return 'AI 配置不完整';
    return 'AI 已配置 (${aiConfig.providerDisplayName})';
  }
  
  /// 获取所有集成服务配置
  Map<String, IntegrationConfig> get integrations => {
    'Notion': notionConfig,
    'Jira': jiraConfig,
    'Slack': slackConfig,
    'Trello': trelloConfig,
  };
  
  /// 获取启用的集成服务数量
  int get enabledIntegrationsCount {
    return integrations.values.where((config) => config.enabled).length;
  }
}
