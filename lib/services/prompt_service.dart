import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import '../models/prompt_template.dart';

/// 提示词管理服务
class PromptService {
  static const String _promptsKey = 'prompt_templates';
  static const Uuid _uuid = Uuid();
  static SharedPreferences? _prefs;
  
  /// 获取SharedPreferences实例
  Future<SharedPreferences> get _preferences async {
    _prefs ??= await SharedPreferences.getInstance();
    return _prefs!;
  }
  
  /// 获取特定集成的提示词列表
  Future<List<PromptTemplate>> getPromptsByIntegration(String integrationName) async {
    try {
      final allPrompts = await _getAllPrompts();
      return allPrompts.where((prompt) => prompt.integrationName == integrationName).toList();
    } catch (e) {
      print('获取提示词失败: $e');
      return [];
    }
  }
  
  /// 获取所有提示词
  Future<List<PromptTemplate>> _getAllPrompts() async {
    try {
      final prefs = await _preferences;
      final promptsJson = prefs.getString(_promptsKey);
      
      if (promptsJson == null) {
        // 首次使用，创建默认提示词
        return await _createDefaultPrompts();
      }
      
      final List<dynamic> promptsList = jsonDecode(promptsJson);
      return promptsList.map((json) => PromptTemplate.fromJson(json as Map<String, dynamic>)).toList();
    } catch (e) {
      print('获取所有提示词失败: $e');
      return [];
    }
  }
  
  /// 创建默认提示词
  Future<List<PromptTemplate>> _createDefaultPrompts() async {
    final defaultPrompts = [
      PromptTemplate.createDefault('Notion'),
      PromptTemplate.createDefault('Jira'),
      PromptTemplate.createDefault('Slack'),
      PromptTemplate.createDefault('Trello'),
    ];
    
    await _saveAllPrompts(defaultPrompts);
    return defaultPrompts;
  }
  
  /// 保存提示词
  Future<void> savePrompt(PromptTemplate prompt) async {
    try {
      final allPrompts = await _getAllPrompts();
      
      // 检查是否已存在
      final existingIndex = allPrompts.indexWhere((p) => p.id == prompt.id);
      
      if (existingIndex != -1) {
        // 更新现有提示词
        allPrompts[existingIndex] = prompt.copyWith(updatedAt: DateTime.now());
      } else {
        // 添加新提示词
        allPrompts.add(prompt);
      }
      
      await _saveAllPrompts(allPrompts);
    } catch (e) {
      print('保存提示词失败: $e');
      rethrow;
    }
  }
  
  /// 删除提示词
  Future<void> deletePrompt(String promptId) async {
    try {
      final allPrompts = await _getAllPrompts();
      allPrompts.removeWhere((prompt) => prompt.id == promptId);
      await _saveAllPrompts(allPrompts);
    } catch (e) {
      print('删除提示词失败: $e');
      rethrow;
    }
  }
  
  /// 复制提示词
  Future<PromptTemplate> duplicatePrompt(String promptId, String newName) async {
    try {
      final allPrompts = await _getAllPrompts();
      final originalPrompt = allPrompts.firstWhere((p) => p.id == promptId);
      
      final now = DateTime.now();
      final duplicatedPrompt = originalPrompt.copyWith(
        id: _uuid.v4(),
        name: newName,
        isDefault: false,
        createdAt: now,
        updatedAt: now,
      );
      
      await savePrompt(duplicatedPrompt);
      return duplicatedPrompt;
    } catch (e) {
      print('复制提示词失败: $e');
      rethrow;
    }
  }
  
  /// 设置默认提示词
  Future<void> setDefaultPrompt(String promptId) async {
    try {
      final allPrompts = await _getAllPrompts();
      final targetPrompt = allPrompts.firstWhere((p) => p.id == promptId);
      
      // 取消同集成下其他提示词的默认状态
      for (int i = 0; i < allPrompts.length; i++) {
        if (allPrompts[i].integrationName == targetPrompt.integrationName) {
          allPrompts[i] = allPrompts[i].copyWith(isDefault: false);
        }
      }
      
      // 设置目标提示词为默认
      final targetIndex = allPrompts.indexWhere((p) => p.id == promptId);
      if (targetIndex != -1) {
        allPrompts[targetIndex] = allPrompts[targetIndex].copyWith(
          isDefault: true,
          updatedAt: DateTime.now(),
        );
      }
      
      await _saveAllPrompts(allPrompts);
    } catch (e) {
      print('设置默认提示词失败: $e');
      rethrow;
    }
  }
  
  /// 获取默认提示词
  Future<PromptTemplate?> getDefaultPrompt(String integrationName) async {
    try {
      final prompts = await getPromptsByIntegration(integrationName);
      return prompts.where((p) => p.isDefault).firstOrNull;
    } catch (e) {
      print('获取默认提示词失败: $e');
      return null;
    }
  }
  
  /// 保存所有提示词
  Future<void> _saveAllPrompts(List<PromptTemplate> prompts) async {
    try {
      final prefs = await _preferences;
      final promptsJson = jsonEncode(prompts.map((p) => p.toJson()).toList());
      await prefs.setString(_promptsKey, promptsJson);
    } catch (e) {
      print('保存所有提示词失败: $e');
      rethrow;
    }
  }
  
  /// 重置为默认提示词
  Future<void> resetToDefaults() async {
    try {
      final prefs = await _preferences;
      await prefs.remove(_promptsKey);
      await _createDefaultPrompts();
    } catch (e) {
      print('重置提示词失败: $e');
      rethrow;
    }
  }
  
  /// 导出提示词
  Future<String> exportPrompts() async {
    try {
      final allPrompts = await _getAllPrompts();
      return jsonEncode(allPrompts.map((p) => p.toJson()).toList());
    } catch (e) {
      print('导出提示词失败: $e');
      rethrow;
    }
  }
  
  /// 导入提示词
  Future<void> importPrompts(String jsonData) async {
    try {
      final List<dynamic> promptsList = jsonDecode(jsonData);
      final prompts = promptsList.map((json) => PromptTemplate.fromJson(json as Map<String, dynamic>)).toList();
      
      // 为导入的提示词生成新的ID
      final now = DateTime.now();
      final importedPrompts = prompts.map((p) => p.copyWith(
        id: _uuid.v4(),
        createdAt: now,
        updatedAt: now,
      )).toList();
      
      await _saveAllPrompts(importedPrompts);
    } catch (e) {
      print('导入提示词失败: $e');
      rethrow;
    }
  }
}
