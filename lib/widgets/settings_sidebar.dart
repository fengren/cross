import 'package:flutter/material.dart';
import '../models/app_config.dart';
import '../models/ai_provider.dart';
import '../services/config_service.dart';
import '../services/notion_service.dart';
import '../services/jira_service.dart';
import '../theme/app_theme.dart';
import 'prompt_management_dialog.dart';
import 'jira_project_dialog.dart';

/// 设置侧边栏
class SettingsSidebar extends StatefulWidget {
  final VoidCallback? onClose;
  
  const SettingsSidebar({
    super.key,
    this.onClose,
  });
  
  @override
  State<SettingsSidebar> createState() => _SettingsSidebarState();
}

class _SettingsSidebarState extends State<SettingsSidebar> {
  final ConfigService _configService = ConfigService();
  
  // AI配置控制器
  final TextEditingController _aiApiKeyController = TextEditingController();
  final TextEditingController _aiBaseUrlController = TextEditingController();
  final TextEditingController _aiModelController = TextEditingController();
  
  // 集成服务控制器
  final Map<String, TextEditingController> _integrationControllers = {};
  final Map<String, TextEditingController> _databaseIdControllers = {};
  final Map<String, bool> _showApiKeys = {};
  final Map<String, bool> _requireReviewFlags = {};
  
  // Jira 专用控制器
  final TextEditingController _jiraBearerTokenController = TextEditingController();
  final TextEditingController _jiraBaseUrlController = TextEditingController();
  bool _showJiraBearerToken = false;
  
  AppConfig _currentConfig = AppConfig.defaultConfig;
  bool _isLoading = true;
  bool _isSaving = false;
  
  @override
  void initState() {
    super.initState();
    _loadConfig();
  }
  
  @override
  void dispose() {
    _aiApiKeyController.dispose();
    _aiBaseUrlController.dispose();
    _aiModelController.dispose();
    for (final controller in _integrationControllers.values) {
      controller.dispose();
    }
    for (final controller in _databaseIdControllers.values) {
      controller.dispose();
    }
    _jiraBearerTokenController.dispose();
    _jiraBaseUrlController.dispose();
    super.dispose();
  }
  
  /// 加载配置
  Future<void> _loadConfig() async {
    try {
      final config = await _configService.getConfig();
      print('加载配置: AI enabled=${config.aiConfig.enabled}, provider=${config.aiConfig.provider}');
      if (!mounted) return;
      
      setState(() {
        _currentConfig = config;
        
        // AI配置
        _aiApiKeyController.text = config.aiConfig.apiKey;
        _aiBaseUrlController.text = config.aiConfig.baseUrl;
        _aiModelController.text = config.aiConfig.modelName;
        
        // 清理旧的控制器
        for (final controller in _integrationControllers.values) {
          controller.dispose();
        }
        for (final controller in _databaseIdControllers.values) {
          controller.dispose();
        }
        _integrationControllers.clear();
        _databaseIdControllers.clear();
        _showApiKeys.clear();
        _requireReviewFlags.clear();
        
        // 初始化集成服务控制器
        for (final entry in config.integrations.entries) {
          final serviceName = entry.key;
          final integrationConfig = entry.value;
          
          _integrationControllers[serviceName] = TextEditingController(text: integrationConfig.apiKey);
          _databaseIdControllers[serviceName] = TextEditingController(text: integrationConfig.databaseId ?? '');
          _showApiKeys[serviceName] = false;
          _requireReviewFlags[serviceName] = integrationConfig.requireReview;
        }
        
        // 初始化 Jira 专用控制器
        _jiraBearerTokenController.text = config.jiraConfig.additionalSettings['bearerToken'] as String? ?? '';
        _jiraBaseUrlController.text = config.jiraConfig.baseUrl;
        
        _isLoading = false;
      });
    } catch (e) {
      print('加载配置失败: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }
  
  /// 保存配置
  Future<void> _saveConfig() async {
    if (_isSaving) return;
    
    setState(() {
      _isSaving = true;
    });
    
    try {
      // 更新AI配置
      final updatedAIConfig = _currentConfig.aiConfig.copyWith(
        apiKey: _aiApiKeyController.text.trim(),
        baseUrl: _aiBaseUrlController.text.trim(),
        modelName: _aiModelController.text.trim(),
      );
      
      // 更新集成服务配置
      final updatedIntegrations = <String, IntegrationConfig>{};
      for (final entry in _currentConfig.integrations.entries) {
        final serviceName = entry.key;
        final currentConfig = entry.value;
        final controller = _integrationControllers[serviceName];
        final databaseController = _databaseIdControllers[serviceName];
        final requireReview = _requireReviewFlags[serviceName] ?? true;
        
        if (controller != null) {
          updatedIntegrations[serviceName] = currentConfig.copyWith(
            apiKey: controller.text.trim(),
            databaseId: databaseController?.text.trim().isEmpty == true 
                ? null 
                : databaseController?.text.trim(),
            requireReview: requireReview,
          );
        }
      }
      
      // 更新 Jira 配置
      final updatedJiraConfig = _currentConfig.jiraConfig.copyWith(
        apiKey: '', // Jira 不需要 API Key
        baseUrl: _jiraBaseUrlController.text.trim(),
        additionalSettings: {
          ..._currentConfig.jiraConfig.additionalSettings,
          'bearerToken': _jiraBearerTokenController.text.trim(),
        },
      );
      
      final updatedConfig = _currentConfig.copyWith(
        aiConfig: updatedAIConfig,
        notionConfig: updatedIntegrations['Notion'] ?? _currentConfig.notionConfig,
        jiraConfig: updatedJiraConfig,
        slackConfig: updatedIntegrations['Slack'] ?? _currentConfig.slackConfig,
        trelloConfig: updatedIntegrations['Trello'] ?? _currentConfig.trelloConfig,
      );
      
      await _configService.saveConfig(updatedConfig);
      
      setState(() {
        _currentConfig = updatedConfig;
      });
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: const Icon(
                    Icons.check,
                    color: AppTheme.successColor,
                    size: 16,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    '配置已保存',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
            backgroundColor: AppTheme.successColor,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            margin: const EdgeInsets.all(16),
          ),
        );
      }
    } catch (e) {
      print('保存配置失败: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: const Icon(
                    Icons.error,
                    color: AppTheme.errorColor,
                    size: 16,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    '保存失败: $e',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
            backgroundColor: AppTheme.errorColor,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            margin: const EdgeInsets.all(16),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }
  
  /// 重置配置
  Future<void> _resetConfig() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('重置配置'),
        content: const Text('确定要重置所有配置为默认值吗？此操作不可撤销。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(
              foregroundColor: AppTheme.errorColor,
            ),
            child: const Text('重置'),
          ),
        ],
      ),
    );
    
    if (confirmed == true) {
      try {
        await _configService.resetConfig();
        await _loadConfig();
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('配置已重置'),
              backgroundColor: AppTheme.successColor,
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              margin: const EdgeInsets.all(16),
            ),
          );
        }
      } catch (e) {
        print('重置配置失败: $e');
      }
    }
  }
  
  @override
  Widget build(BuildContext context) {
    return FocusScope(
      child: Container(
        width: 400,
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 20,
              offset: const Offset(-5, 0),
            ),
          ],
        ),
        child: Column(
          children: [
            _buildHeader(),
            Expanded(
              child: _isLoading
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: AppTheme.primaryColor,
                      ),
                    )
                  : _buildContent(),
            ),
          ],
        ),
      ),
    );
  }
  
  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: Theme.of(context).dividerColor.withOpacity(0.1),
            width: 1,
          ),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppTheme.primaryColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.settings,
              color: AppTheme.primaryColor,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '设置',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: widget.onClose,
            icon: const Icon(Icons.close),
            style: IconButton.styleFrom(
              backgroundColor: Theme.of(context).cardColor,
              foregroundColor: Theme.of(context).textTheme.bodyMedium?.color,
            ),
          ),
        ],
      ),
    );
  }
  
  Widget _buildContent() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // AI 配置区域
          _buildAIConfigSection(),
          
          const SizedBox(height: 30),
          
          // 集成服务配置区域
          _buildIntegrationsSection(),
          
          const SizedBox(height: 30),
          
          // 操作按钮
          _buildActionButtons(),
          
          // 底部间距，确保内容完全可见
          const SizedBox(height: 20),
        ],
      ),
    );
  }
  
  Widget _buildAIConfigSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppTheme.accentColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.psychology,
                color: AppTheme.accentColor,
                size: 18,
              ),
            ),
            const SizedBox(width: 10),
            Text(
              'AI 配置',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: _currentConfig.aiConfig.enabled 
                    ? AppTheme.successColor.withOpacity(0.1)
                    : Colors.grey.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                _currentConfig.aiConfig.enabled ? '已启用' : '未启用',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: _currentConfig.aiConfig.enabled 
                      ? AppTheme.successColor
                      : Colors.grey,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        
        const SizedBox(height: 20),
        
        // AI配置卡片
        Container(
          margin: const EdgeInsets.only(bottom: 16),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Theme.of(context).brightness == Brightness.dark 
                ? const Color(0xFF1E293B)
                : Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: _currentConfig.aiConfig.enabled 
                  ? AppTheme.accentColor.withOpacity(0.3)
                  : Colors.grey.withOpacity(0.2),
              width: _currentConfig.aiConfig.enabled ? 2 : 1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // AI服务头部
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppTheme.accentColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.psychology,
                      color: AppTheme.accentColor,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              'AI 服务',
                              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: _currentConfig.aiConfig.enabled 
                                    ? AppTheme.successColor.withOpacity(0.1)
                                    : Colors.grey.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                _currentConfig.aiConfig.enabled ? '已启用' : '未启用',
                                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                  color: _currentConfig.aiConfig.enabled 
                                      ? AppTheme.successColor
                                      : Colors.grey,
                                  fontWeight: FontWeight.w500,
                                  fontSize: 10,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'AI 内容处理和生成服务',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Theme.of(context).textTheme.bodySmall?.color?.withOpacity(0.7),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: _currentConfig.aiConfig.enabled,
                    onChanged: (value) async {
                      if (!mounted) return;
                      print('设置AI启用状态: $value');
                      await _configService.setAIEnabled(value);
                      if (mounted) {
                        await _loadConfig();
                        print('AI启用状态已更新');
                      }
                    },
                    activeColor: AppTheme.accentColor,
                  ),
                ],
              ),
              
              if (_currentConfig.aiConfig.enabled) ...[
                const SizedBox(height: 20),
                
                // AI提供商选择
                Container(
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: Theme.of(context).dividerColor.withOpacity(0.3),
                    ),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: DropdownButtonFormField<AIProvider>(
                    value: _currentConfig.aiConfig.provider,
                    decoration: const InputDecoration(
                      labelText: 'AI 提供商',
                      hintText: '选择AI提供商',
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 16),
                    ),
                    items: AIProvider.values.map((provider) {
                      return DropdownMenuItem<AIProvider>(
                        value: provider,
                        child: Text(AIConfig(provider: provider, apiKey: '', baseUrl: '', modelName: '').providerDisplayName),
                      );
                    }).toList(),
                    onChanged: (provider) {
                      if (provider != null && mounted) {
                        final newBaseUrl = AIConfig.getDefaultBaseUrl(provider);
                        final newModelName = AIConfig.getDefaultModelName(provider);
                        
                        setState(() {
                          _currentConfig = _currentConfig.copyWith(
                            aiConfig: _currentConfig.aiConfig.copyWith(
                              provider: provider,
                              baseUrl: newBaseUrl,
                              modelName: newModelName,
                            ),
                          );
                        });
                        
                        // 在setState之外更新控制器文本
                        if (mounted) {
                          _aiBaseUrlController.text = newBaseUrl;
                          _aiModelController.text = newModelName;
                        }
                      }
                    },
                  ),
                ),
                
                const SizedBox(height: 16),
                
                // API Key
                _buildInputField(
                  controller: _aiApiKeyController,
                  label: 'API Key',
                  hint: '输入AI服务的API Key',
                  isPassword: true,
                ),
                
                const SizedBox(height: 16),
                
                // 服务地址
                _buildInputField(
                  controller: _aiBaseUrlController,
                  label: '服务地址',
                  hint: AIConfig.getDefaultBaseUrl(_currentConfig.aiConfig.provider),
                  keyboardType: TextInputType.url,
                ),
                
                const SizedBox(height: 16),
                
                // 模型名称
                _buildInputField(
                  controller: _aiModelController,
                  label: '模型名称',
                  hint: AIConfig.getDefaultModelName(_currentConfig.aiConfig.provider),
                ),
                
                const SizedBox(height: 16),
                
                // 配置状态
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _currentConfig.aiConfig.enabled && _currentConfig.aiConfig.isValid
                        ? AppTheme.successColor.withOpacity(0.1)
                        : AppTheme.errorColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: _currentConfig.aiConfig.enabled && _currentConfig.aiConfig.isValid
                          ? AppTheme.successColor.withOpacity(0.3)
                          : AppTheme.errorColor.withOpacity(0.3),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _currentConfig.aiConfig.enabled && _currentConfig.aiConfig.isValid ? Icons.check_circle : Icons.error,
                        color: _currentConfig.aiConfig.enabled && _currentConfig.aiConfig.isValid ? AppTheme.successColor : AppTheme.errorColor,
                        size: 16,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _currentConfig.aiConfig.enabled 
                              ? (_currentConfig.aiConfig.isValid ? 'AI配置有效' : 'AI配置不完整')
                              : '请先启用AI功能',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: _currentConfig.aiConfig.enabled && _currentConfig.aiConfig.isValid ? AppTheme.successColor : AppTheme.errorColor,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
  
  
  Widget _buildIntegrationsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppTheme.primaryColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.integration_instructions,
                color: AppTheme.primaryColor,
                size: 18,
              ),
            ),
            const SizedBox(width: 10),
            Text(
              '集成服务',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: AppTheme.primaryColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '${_currentConfig.enabledIntegrationsCount}/${_currentConfig.integrations.length}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AppTheme.primaryColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        
        const SizedBox(height: 20),
        
        // 集成服务列表
        ..._currentConfig.integrations.entries.map((entry) {
          final serviceName = entry.key;
          final integrationConfig = entry.value;
          return _buildIntegrationCard(serviceName, integrationConfig);
        }).toList(),
      ],
    );
  }
  
  Widget _buildIntegrationCard(String serviceName, IntegrationConfig config) {
    final controller = _integrationControllers[serviceName];
    final showApiKey = _showApiKeys[serviceName] ?? false;
    
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).brightness == Brightness.dark 
            ? const Color(0xFF1E293B)
            : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: config.enabled 
              ? _getServiceColor(serviceName).withOpacity(0.3)
              : Colors.grey.withOpacity(0.2),
          width: config.enabled ? 2 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 服务头部
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: _getServiceColor(serviceName).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  _getServiceIcon(serviceName),
                  color: _getServiceColor(serviceName),
                  size: 18,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          serviceName,
                          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: config.enabled 
                                ? AppTheme.successColor.withOpacity(0.1)
                                : Colors.grey.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            config.enabled ? '已启用' : '未启用',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: config.enabled 
                                  ? AppTheme.successColor
                                  : Colors.grey,
                              fontWeight: FontWeight.w500,
                              fontSize: 10,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _getServiceDescription(serviceName),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).textTheme.bodySmall?.color?.withOpacity(0.7),
                      ),
                    ),
                  ],
                ),
              ),
              Switch(
                value: config.enabled,
                onChanged: (value) async {
                  await _configService.setIntegrationEnabled(serviceName, value);
                  await _loadConfig();
                },
                activeColor: _getServiceColor(serviceName),
              ),
            ],
          ),
          
            // 配置输入区域
          if (config.enabled) ...[
            const SizedBox(height: 16),
            // 非 Jira 服务显示 API Key 输入框
            if (serviceName.toLowerCase() != 'jira') ...[
              _buildInputField(
                controller: controller!,
                label: 'API Key',
                hint: _getServiceApiKeyHint(serviceName),
                isPassword: !showApiKey,
                suffixIcon: IconButton(
                  icon: Icon(showApiKey ? Icons.visibility_off : Icons.visibility),
                  onPressed: () {
                    setState(() {
                      _showApiKeys[serviceName] = !showApiKey;
                    });
                  },
                ),
              ),
            ],
            
            // Notion 专用：Database ID
            if (serviceName.toLowerCase() == 'notion') ...[
              const SizedBox(height: 12),
              _buildInputField(
                controller: _databaseIdControllers[serviceName]!,
                label: 'Database ID',
                hint: '输入Notion Database ID',
              ),
              const SizedBox(height: 12),
              // 数据库属性验证按钮
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _validateNotionDatabase,
                  icon: const Icon(Icons.verified_user, size: 16),
                  label: const Text('验证数据库属性'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _getServiceColor(serviceName),
                    side: BorderSide(color: _getServiceColor(serviceName)),
                  ),
                ),
              ),
            ],
            
            // Jira 专用：Bearer Token 和项目配置
            if (serviceName.toLowerCase() == 'jira') ...[
              const SizedBox(height: 12),
              _buildInputField(
                controller: _jiraBearerTokenController,
                label: 'Bearer Token',
                hint: '输入Jira Bearer Token',
                isPassword: !_showJiraBearerToken,
                suffixIcon: IconButton(
                  icon: Icon(_showJiraBearerToken ? Icons.visibility_off : Icons.visibility),
                  onPressed: () {
                    setState(() {
                      _showJiraBearerToken = !_showJiraBearerToken;
                    });
                  },
                ),
              ),
              const SizedBox(height: 12),
              _buildInputField(
                controller: _jiraBaseUrlController,
                label: 'Base URL',
                hint: 'https://your-domain.atlassian.net',
                keyboardType: TextInputType.url,
              ),
              const SizedBox(height: 12),
              // 显示当前项目信息
              if (config.additionalSettings['projectName'] != null) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _getServiceColor(serviceName).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: _getServiceColor(serviceName).withOpacity(0.3),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.bug_report,
                        color: _getServiceColor(serviceName),
                        size: 16,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '当前项目: ${config.additionalSettings['projectName']}',
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            Text(
                              'Issue 类型: ${config.additionalSettings['issueType'] ?? 'Task'}',
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: Colors.grey[600],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],
              // 详细调试信息
              Container(
                margin: const EdgeInsets.only(top: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.blue.withOpacity(0.05),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: Colors.blue.withOpacity(0.2),
                    width: 1,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.bug_report,
                          size: 16,
                          color: Colors.blue[700],
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '调试信息',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: Colors.blue[700],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    _buildDebugInfoRow('配置状态', config.isValid ? '✅ 有效' : '❌ 无效'),
                    _buildDebugInfoRow('启用状态', config.enabled ? '✅ 已启用' : '❌ 未启用'),
                    _buildDebugInfoRow('Base URL', config.baseUrl.isNotEmpty ? '✅ ${config.baseUrl}' : '❌ 未设置'),
                    _buildDebugInfoRow('用户名', config.additionalSettings['username']?.isNotEmpty == true 
                        ? '✅ ${config.additionalSettings['username']}' 
                        : '❌ 未设置'),
                    _buildDebugInfoRow('密码', (config.additionalSettings['password'] as String?)?.isNotEmpty == true 
                        ? '✅ 已设置 (${(config.additionalSettings['password'] as String).length} 字符)' 
                        : '❌ 未设置'),
                    _buildDebugInfoRow('项目Key', config.additionalSettings['projectKey']?.isNotEmpty == true 
                        ? '✅ ${config.additionalSettings['projectKey']}' 
                        : '❌ 未设置'),
                    _buildDebugInfoRow('项目名称', config.additionalSettings['projectName']?.isNotEmpty == true 
                        ? '✅ ${config.additionalSettings['projectName']}' 
                        : '❌ 未设置'),
                    _buildDebugInfoRow('Issue类型', config.additionalSettings['issueType']?.isNotEmpty == true 
                        ? '✅ ${config.additionalSettings['issueType']}' 
                        : '❌ 未设置'),
                    if (config.additionalSettings['availableProjects'] != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        '可用项目: ${(config.additionalSettings['availableProjects'] as List).length} 个',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Colors.blue[600],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              
              // 验证凭据并获取项目按钮
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _validateJiraAndGetProjects,
                  icon: const Icon(Icons.verified_user, size: 16),
                  label: const Text('验证凭据并获取项目'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _getServiceColor(serviceName),
                    side: BorderSide(color: _getServiceColor(serviceName)),
                  ),
                ),
              ),
            ],
            
            const SizedBox(height: 12),
            
            // 是否需要审核
            Row(
              children: [
                Expanded(
                  child: Text(
                    '需要审核',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                Switch(
                  value: _requireReviewFlags[serviceName] ?? true,
                  onChanged: (value) {
                    setState(() {
                      _requireReviewFlags[serviceName] = value;
                    });
                  },
                  activeColor: _getServiceColor(serviceName),
                ),
              ],
            ),
            
            const SizedBox(height: 12),
            
            // 管理提示词按钮
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (context) => PromptManagementDialog(
                        integrationName: serviceName,
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.auto_fix_high, size: 16),
                label: const Text('管理提示词'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _getServiceColor(serviceName),
                  side: BorderSide(color: _getServiceColor(serviceName).withOpacity(0.3)),
                ),
              ),
            ),
            
            const SizedBox(height: 12),
            
            // 配置状态
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: config.isValid 
                    ? AppTheme.successColor.withOpacity(0.1)
                    : AppTheme.errorColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: config.isValid 
                      ? AppTheme.successColor.withOpacity(0.3)
                      : AppTheme.errorColor.withOpacity(0.3),
                  width: 1,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    config.isValid ? Icons.check_circle : Icons.warning,
                    color: config.isValid ? AppTheme.successColor : AppTheme.errorColor,
                    size: 16,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          config.isValid ? '配置有效' : '配置不完整',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: config.isValid ? AppTheme.successColor : AppTheme.errorColor,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (!config.isValid) ...[
                          const SizedBox(height: 2),
                          Text(
                            '请填写API Key以启用此服务',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: AppTheme.errorColor.withOpacity(0.8),
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
  
  Widget _buildInputField({
    required TextEditingController controller,
    required String label,
    required String hint,
    bool isPassword = false,
    bool readOnly = false,
    TextInputType keyboardType = TextInputType.text,
    Widget? suffixIcon,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          obscureText: isPassword,
          readOnly: readOnly,
          keyboardType: keyboardType,
          onTap: () {
            print('TextField tapped: $label');
          },
          onChanged: (value) {
            print('TextField changed: $label = $value');
          },
          decoration: InputDecoration(
            hintText: hint,
            border: const OutlineInputBorder(),
            suffixIcon: suffixIcon,
          ),
        ),
      ],
    );
  }
  
  Widget _buildActionButtons() {
    return Column(
      children: [
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: _isSaving ? null : _saveConfig,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primaryColor,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: _isSaving
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 2,
                    ),
                  )
                : const Text(
                    '保存配置',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
          ),
        ),
        
        const SizedBox(height: 12),
        
        SizedBox(
          width: double.infinity,
          child: OutlinedButton(
            onPressed: _resetConfig,
            style: OutlinedButton.styleFrom(
              foregroundColor: AppTheme.errorColor,
              side: BorderSide(color: AppTheme.errorColor.withOpacity(0.3)),
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text(
              '重置配置',
              style: TextStyle(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ],
    );
  }
  
  /// 获取服务图标
  IconData _getServiceIcon(String serviceName) {
    switch (serviceName.toLowerCase()) {
      case 'notion':
        return Icons.article;
      case 'jira':
        return Icons.bug_report;
      case 'slack':
        return Icons.chat;
      case 'trello':
        return Icons.dashboard;
      default:
        return Icons.integration_instructions;
    }
  }
  
  /// 获取服务颜色
  Color _getServiceColor(String serviceName) {
    switch (serviceName.toLowerCase()) {
      case 'notion':
        return const Color(0xFF000000);
      case 'jira':
        return const Color(0xFF0052CC);
      case 'slack':
        return const Color(0xFF4A154B);
      case 'trello':
        return const Color(0xFF0079BF);
      default:
        return AppTheme.primaryColor;
    }
  }
  
  /// 获取服务描述
  String _getServiceDescription(String serviceName) {
    switch (serviceName.toLowerCase()) {
      case 'notion':
        return '知识管理和文档协作平台';
      case 'jira':
        return '项目管理和问题跟踪工具';
      case 'slack':
        return '团队沟通和协作平台';
      case 'trello':
        return '看板式项目管理工具';
      default:
        return '第三方集成服务';
    }
  }
  
  /// 获取服务API Key提示
  String _getServiceApiKeyHint(String serviceName) {
    switch (serviceName.toLowerCase()) {
      case 'notion':
        return '输入Notion Integration Token';
      case 'jira':
        return '输入Jira API Token';
      case 'slack':
        return '输入Slack Bot Token';
      case 'trello':
        return '输入Trello API Key';
      default:
        return '输入API Key';
    }
  }
  
  /// 验证 Notion 数据库属性
  Future<void> _validateNotionDatabase() async {
    try {
      // 显示加载对话框
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const AlertDialog(
          content: Row(
            children: [
              CircularProgressIndicator(),
              SizedBox(width: 16),
              Text('正在验证数据库属性...'),
            ],
          ),
        ),
      );
      
      // 获取当前 Notion 配置
      final notionConfig = _currentConfig.notionConfig;
      if (!notionConfig.isValid) {
        Navigator.of(context).pop(); // 关闭加载对话框
        _showErrorDialog('配置无效', '请先配置 Notion API Key 和 Base URL');
        return;
      }
      
      if (notionConfig.databaseId == null || notionConfig.databaseId!.isEmpty) {
        Navigator.of(context).pop(); // 关闭加载对话框
        _showErrorDialog('数据库 ID 未配置', '请先输入 Notion Database ID');
        return;
      }
      
      // 验证数据库属性
      final validationResult = await NotionService.validateDatabaseProperties(notionConfig);
      
      Navigator.of(context).pop(); // 关闭加载对话框
      
      // 显示验证结果
      _showValidationResult(validationResult);
      
    } catch (e) {
      Navigator.of(context).pop(); // 关闭加载对话框
      _showErrorDialog('验证失败', '验证过程中出现错误：$e');
    }
  }
  
  /// 显示验证结果
  void _showValidationResult(Map<String, String> result) {
    final hasError = result.containsKey('error');
    final hasWarning = result.containsKey('warning');
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Icon(
              hasError ? Icons.error : (hasWarning ? Icons.warning : Icons.check_circle),
              color: hasError ? Colors.red : (hasWarning ? Colors.orange : Colors.green),
            ),
            const SizedBox(width: 8),
            Text(hasError ? '验证失败' : (hasWarning ? '验证警告' : '验证成功')),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (result.containsKey('error'))
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.red.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    result['error']!,
                    style: const TextStyle(color: Colors.red),
                  ),
                ),
              if (result.containsKey('warning'))
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.orange.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    result['warning']!,
                    style: const TextStyle(color: Colors.orange),
                  ),
                ),
              if (result.containsKey('title_property')) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.green.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    result['title_property']!,
                    style: const TextStyle(color: Colors.green, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
              if (result.containsKey('available_properties')) ...[
                const SizedBox(height: 12),
                const Text(
                  '可用属性：',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.grey.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    result['available_properties']!,
                    style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                  ),
                ),
              ],
              if (result.containsKey('recommendation')) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.blue.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    result['recommendation']!,
                    style: const TextStyle(color: Colors.blue),
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('确定'),
          ),
        ],
      ),
    );
  }
  
  /// 构建调试信息行
  Widget _buildDebugInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(
              '$label:',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w500,
                color: Colors.grey[700],
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontFamily: 'monospace',
                fontSize: 11,
              ),
            ),
          ),
        ],
      ),
    );
  }
  
  /// 显示错误对话框
  void _showErrorDialog(String title, String message) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.error, color: Colors.red),
            const SizedBox(width: 8),
            Text(title),
          ],
        ),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('确定'),
          ),
        ],
      ),
    );
  }
  
  /// 验证 Jira 凭据并获取项目
  Future<void> _validateJiraAndGetProjects() async {
    print('SettingsSidebar: ========== 开始 Jira 凭据验证 ==========');
    
    try {
      // 先保存当前的 Jira 配置
      final bearerToken = _jiraBearerTokenController.text.trim();
      final baseUrl = _jiraBaseUrlController.text.trim();
      
      print('SettingsSidebar: 用户输入信息:');
      print('SettingsSidebar:   - Bearer Token: "${'*' * bearerToken.length}" (长度: ${bearerToken.length})');
      print('SettingsSidebar:   - Base URL: "$baseUrl" (长度: ${baseUrl.length})');
      
      final updatedJiraConfig = _currentConfig.jiraConfig.copyWith(
        apiKey: '', // Jira 不需要 API Key
        baseUrl: baseUrl,
        additionalSettings: {
          ..._currentConfig.jiraConfig.additionalSettings,
          'bearerToken': bearerToken,
        },
      );
      
      print('SettingsSidebar: 构建的配置:');
      print('SettingsSidebar:   - 配置有效: ${updatedJiraConfig.isValid}');
      print('SettingsSidebar:   - Base URL: "${updatedJiraConfig.baseUrl}"');
      print('SettingsSidebar:   - Bearer Token 长度: ${(updatedJiraConfig.additionalSettings['bearerToken'] as String?)?.length ?? 0}');
      
      // 显示加载对话框
      print('SettingsSidebar: 显示加载对话框');
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const AlertDialog(
          content: Row(
            children: [
              CircularProgressIndicator(),
              SizedBox(width: 16),
              Text('正在验证凭据...'),
            ],
          ),
        ),
      );
      
      // 验证凭据
      print('SettingsSidebar: 开始调用 JiraService.testConnection');
      final isValid = await JiraService.testConnection(updatedJiraConfig);
      print('SettingsSidebar: JiraService.testConnection 返回结果: $isValid');
      
      Navigator.of(context).pop(); // 关闭加载对话框
      print('SettingsSidebar: 关闭加载对话框');
      
      if (!isValid) {
        print('SettingsSidebar: ❌ 凭据验证失败');
        _showErrorDialog('验证失败', '用户名或密码不正确，请检查凭据。\n\n请查看控制台日志获取详细错误信息。');
        return;
      }
      
      print('SettingsSidebar: ✅ 凭据验证成功，准备显示项目选择对话框');
      
      // 显示项目选择对话框
      final result = await showDialog<bool>(
        context: context,
        builder: (context) => JiraProjectDialog(
          jiraConfig: updatedJiraConfig,
        ),
      );
      
      if (result == true) {
        // 重新加载配置
        await _loadConfig();
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: const Icon(
                      Icons.check,
                      color: AppTheme.successColor,
                      size: 16,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'Jira 项目配置已保存',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
              backgroundColor: AppTheme.successColor,
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              margin: const EdgeInsets.all(16),
            ),
          );
        }
      }
    } catch (e) {
      Navigator.of(context).pop(); // 关闭加载对话框
      _showErrorDialog('验证失败', '验证过程中出现错误：$e');
    }
  }
}
