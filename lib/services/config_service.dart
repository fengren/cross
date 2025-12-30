import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/app_config.dart';
import '../models/ai_provider.dart';

/// 配置服务
class ConfigService {
  static const String _configKey = 'app_config';
  static SharedPreferences? _prefs;
  
  /// 获取SharedPreferences实例
  Future<SharedPreferences> get _preferences async {
    _prefs ??= await SharedPreferences.getInstance();
    return _prefs!;
  }
  
  /// 获取应用配置
  Future<AppConfig> getConfig() async {
    try {
      final prefs = await _preferences;
      final configJson = prefs.getString(_configKey);
      
      if (configJson != null) {
        final configData = jsonDecode(configJson) as Map<String, dynamic>;
        return AppConfig.fromJson(configData);
      }
      
      return AppConfig.defaultConfig;
    } catch (e) {
      print('获取配置失败: $e');
      return AppConfig.defaultConfig;
    }
  }
  
  /// 保存应用配置
  Future<void> saveConfig(AppConfig config) async {
    try {
      final prefs = await _preferences;
      final configJson = jsonEncode(config.toJson());
      await prefs.setString(_configKey, configJson);
    } catch (e) {
      print('保存配置失败: $e');
      rethrow;
    }
  }
  
  /// 更新AI配置
  Future<void> updateAIConfig(AIConfig aiConfig) async {
    final config = await getConfig();
    final updatedConfig = config.copyWith(aiConfig: aiConfig);
    await saveConfig(updatedConfig);
  }
  
  /// 启用/禁用AI功能
  Future<void> setAIEnabled(bool enabled) async {
    final config = await getConfig();
    final updatedConfig = config.copyWith(
      aiConfig: config.aiConfig.copyWith(enabled: enabled),
    );
    await saveConfig(updatedConfig);
  }
  
  /// 更新集成服务配置
  Future<void> updateIntegrationConfig(String serviceName, IntegrationConfig integrationConfig) async {
    final config = await getConfig();
    AppConfig updatedConfig;
    
    switch (serviceName.toLowerCase()) {
      case 'notion':
        updatedConfig = config.copyWith(notionConfig: integrationConfig);
        break;
      case 'jira':
        updatedConfig = config.copyWith(jiraConfig: integrationConfig);
        break;
      case 'slack':
        updatedConfig = config.copyWith(slackConfig: integrationConfig);
        break;
      case 'trello':
        updatedConfig = config.copyWith(trelloConfig: integrationConfig);
        break;
      default:
        throw ArgumentError('不支持的集成服务: $serviceName');
    }
    
    await saveConfig(updatedConfig);
  }
  
  /// 启用/禁用集成服务
  Future<void> setIntegrationEnabled(String serviceName, bool enabled) async {
    final config = await getConfig();
    IntegrationConfig? integrationConfig;
    
    switch (serviceName.toLowerCase()) {
      case 'notion':
        integrationConfig = config.notionConfig.copyWith(enabled: enabled);
        break;
      case 'jira':
        integrationConfig = config.jiraConfig.copyWith(enabled: enabled);
        break;
      case 'slack':
        integrationConfig = config.slackConfig.copyWith(enabled: enabled);
        break;
      case 'trello':
        integrationConfig = config.trelloConfig.copyWith(enabled: enabled);
        break;
      default:
        throw ArgumentError('不支持的集成服务: $serviceName');
    }
    
    await updateIntegrationConfig(serviceName, integrationConfig);
  }
  
  /// 重置配置为默认值
  Future<void> resetConfig() async {
    await saveConfig(AppConfig.defaultConfig);
  }
  
  /// 验证AI配置
  Future<bool> validateAIConfig() async {
    final config = await getConfig();
    return config.aiConfig.isValid;
  }
}
