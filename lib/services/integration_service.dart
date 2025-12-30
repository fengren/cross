import '../models/shared_content.dart';
import '../models/app_config.dart';
import 'notion_service.dart';
import 'jira_service.dart';

/// 集成发布服务
class IntegrationService {
  static const String _tag = 'IntegrationService';
  
  /// 发布内容到指定集成
  static Future<List<PublishRecord>> publishToIntegrations({
    required SharedContent content,
    required String processedContent,
    required List<String> integrationNames,
    required AppConfig appConfig,
  }) async {
    final results = <PublishRecord>[];
    
    for (final integrationName in integrationNames) {
      try {
        print('$_tag: 开始发布到 $integrationName');
        
        final publishRecord = await _publishToIntegration(
          content: content,
          processedContent: processedContent,
          integrationName: integrationName,
          appConfig: appConfig,
        );
        
        results.add(publishRecord);
        print('$_tag: 发布到 $integrationName 成功');
      } catch (e) {
        print('$_tag: 发布到 $integrationName 失败: $e');
        
        // 如果是 NotionException，提供更详细的错误信息
        if (e is NotionException) {
          print('$_tag: Notion 错误详情: ${e.message}');
        }
        
        // 如果是 JiraException，提供更详细的错误信息
        if (e is JiraException) {
          print('$_tag: Jira 错误详情: ${e.message}');
        }
        
        // 继续发布到其他集成，不中断整个流程
      }
    }
    
    return results;
  }
  
  /// 发布到单个集成
  static Future<PublishRecord> _publishToIntegration({
    required SharedContent content,
    required String processedContent,
    required String integrationName,
    required AppConfig appConfig,
  }) async {
    switch (integrationName.toLowerCase()) {
      case 'notion':
        return await NotionService.publishToNotion(
          content: content,
          processedContent: processedContent,
          notionConfig: appConfig.notionConfig,
        );
      case 'jira':
        return await JiraService.publishToJira(
          content: content,
          processedContent: processedContent,
          jiraConfig: appConfig.jiraConfig,
        );
      case 'slack':
        throw UnimplementedError('Slack 集成尚未实现');
      case 'trello':
        throw UnimplementedError('Trello 集成尚未实现');
      default:
        throw ArgumentError('不支持的集成: $integrationName');
    }
  }
  
  /// 测试集成连接
  static Future<Map<String, bool>> testIntegrations(AppConfig appConfig) async {
    final results = <String, bool>{};
    
    // 测试 Notion
    if (appConfig.notionConfig.enabled) {
      try {
        results['Notion'] = await NotionService.testConnection(appConfig.notionConfig);
      } catch (e) {
        print('$_tag: 测试 Notion 连接失败: $e');
        results['Notion'] = false;
      }
    }
    
    // 测试 Jira
    if (appConfig.jiraConfig.enabled) {
      try {
        results['Jira'] = await JiraService.testConnection(appConfig.jiraConfig);
      } catch (e) {
        print('$_tag: 测试 Jira 连接失败: $e');
        results['Jira'] = false;
      }
    }
    
    // 其他集成暂时返回 false
    results['Slack'] = false;
    results['Trello'] = false;
    
    return results;
  }
  
  /// 获取可用的集成列表
  static List<String> getAvailableIntegrations(AppConfig appConfig) {
    final available = <String>[];
    
    if (appConfig.notionConfig.enabled && appConfig.notionConfig.isValid) {
      available.add('Notion');
    }
    
    if (appConfig.jiraConfig.enabled && appConfig.jiraConfig.isValid) {
      available.add('Jira');
    }
    
    return available;
  }
  
  /// 获取集成的配置要求
  static Map<String, List<String>> getIntegrationRequirements() {
    return {
      'Notion': [
        'API Key (Integration Token)',
        'Database ID',
      ],
      'Jira': [
        '用户名/邮箱',
        '密码/API Token',
        'Base URL',
        '项目配置',
      ],
      'Slack': [
        'Bot Token',
        'Channel ID',
      ],
      'Trello': [
        'API Key',
        'Token',
        'Board ID',
      ],
    };
  }
  
  /// 验证集成配置
  static Map<String, bool> validateIntegrationConfigs(AppConfig appConfig) {
    return {
      'Notion': appConfig.notionConfig.isValid,
      'Jira': appConfig.jiraConfig.isValid,
      'Slack': appConfig.slackConfig.isValid,
      'Trello': appConfig.trelloConfig.isValid,
    };
  }
}
