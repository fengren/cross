import 'package:flutter/material.dart';
import '../models/shared_content.dart';
import '../models/app_config.dart';
import '../models/prompt_template.dart';
import '../services/ai_service.dart';
import '../services/prompt_service.dart';
import '../services/integration_service.dart';
import '../services/config_service.dart';
import '../theme/app_theme.dart';
import 'review_dialog.dart';

/// 发布对话框
class PublishDialog extends StatefulWidget {
  final SharedContent content;
  
  const PublishDialog({
    super.key,
    required this.content,
  });
  
  @override
  State<PublishDialog> createState() => _PublishDialogState();
}

class _PublishDialogState extends State<PublishDialog> {
  final ConfigService _configService = ConfigService();
  final PromptService _promptService = PromptService();
  
  AppConfig _appConfig = AppConfig.defaultConfig;
  Map<String, List<PromptTemplate>> _promptsByIntegration = {};
  
  // 选择状态
  final Set<String> _selectedIntegrations = {};
  final Map<String, String> _selectedPrompts = {}; // integrationName -> promptId
  
  bool _isLoading = true;
  bool _isProcessing = false;
  String? _error;
  
  @override
  void initState() {
    super.initState();
    _loadData();
  }
  
  /// 加载数据
  Future<void> _loadData() async {
    try {
      final config = await _configService.getConfig();
      final availableIntegrations = IntegrationService.getAvailableIntegrations(config);
      
      // 加载每个集成的提示词
      final promptsByIntegration = <String, List<PromptTemplate>>{};
      for (final integration in availableIntegrations) {
        final prompts = await _promptService.getPromptsByIntegration(integration);
        promptsByIntegration[integration] = prompts;
        
        // 设置默认提示词
        final defaultPrompt = prompts.where((p) => p.isDefault).firstOrNull;
        if (defaultPrompt != null) {
          _selectedPrompts[integration] = defaultPrompt.id;
        }
      }
      
      if (mounted) {
        setState(() {
          _appConfig = config;
          _promptsByIntegration = promptsByIntegration;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = '加载配置失败: $e';
          _isLoading = false;
        });
      }
    }
  }
  
  /// 开始处理
  Future<void> _startProcessing() async {
    if (_selectedIntegrations.isEmpty) {
      _showError('请选择至少一个集成平台');
      return;
    }
    
    // 直接显示审核对话框，不再AI预处理
    _showReviewDialog();
  }
  
  /// 显示审核对话框
  void _showReviewDialog() {
    Navigator.of(context).pop(); // 关闭当前对话框
    
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => ReviewDialog(
          content: widget.content,
          selectedIntegrations: _selectedIntegrations.toList(),
          selectedPrompts: Map.from(_selectedPrompts),
          appConfig: _appConfig,
        ),
        fullscreenDialog: true,
      ),
    );
  }
  
  /// 显示错误
  void _showError(String message) {
    if (mounted) {
      setState(() {
        _error = message;
      });
    }
  }
  
  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
      child: Container(
        width: MediaQuery.of(context).size.width * 0.8,
        height: MediaQuery.of(context).size.height * 0.7,
        constraints: const BoxConstraints(
          maxWidth: 600,
          maxHeight: 500,
          minWidth: 400,
          minHeight: 400,
        ),
        padding: const EdgeInsets.all(24),
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _buildContent(),
      ),
    );
  }
  
  Widget _buildContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildHeader(),
        const SizedBox(height: 20),
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildIntegrationSelection(),
                const SizedBox(height: 20),
                _buildPromptSelection(),
                if (_error != null) ...[
                  const SizedBox(height: 16),
                  _buildErrorWidget(),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        _buildActionButtons(),
      ],
    );
  }
  
  Widget _buildHeader() {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            gradient: AppTheme.primaryGradient,
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(
            Icons.publish,
            color: Colors.white,
            size: 20,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '发布内容',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                '选择集成平台和提示词场景',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).textTheme.bodyMedium?.color?.withOpacity(0.7),
                ),
              ),
            ],
          ),
        ),
        IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.close),
        ),
      ],
    );
  }
  
  Widget _buildIntegrationSelection() {
    final availableIntegrations = IntegrationService.getAvailableIntegrations(_appConfig);
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '选择集成平台',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: availableIntegrations.map((integration) {
            final isSelected = _selectedIntegrations.contains(integration);
            return _buildIntegrationChip(integration, isSelected);
          }).toList(),
        ),
      ],
    );
  }
  
  Widget _buildIntegrationChip(String integration, bool isSelected) {
    return FilterChip(
      label: Text(integration),
      selected: isSelected,
      onSelected: (selected) {
        if (mounted) {
          setState(() {
            if (selected) {
              _selectedIntegrations.add(integration);
            } else {
              _selectedIntegrations.remove(integration);
              _selectedPrompts.remove(integration);
            }
          });
        }
      },
      selectedColor: AppTheme.primaryColor.withOpacity(0.2),
      checkmarkColor: AppTheme.primaryColor,
    );
  }
  
  Widget _buildPromptSelection() {
    if (_selectedIntegrations.isEmpty) {
      return const SizedBox.shrink();
    }
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '选择提示词场景',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 12),
        ..._selectedIntegrations.map((integration) {
          return _buildPromptDropdown(integration);
        }).toList(),
      ],
    );
  }
  
  Widget _buildPromptDropdown(String integration) {
    final prompts = _promptsByIntegration[integration] ?? [];
    final selectedPromptId = _selectedPrompts[integration];
    
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            integration,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            value: selectedPromptId,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            ),
            items: prompts.map((prompt) {
              return DropdownMenuItem<String>(
                value: prompt.id,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (prompt.isDefault) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppTheme.primaryColor.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          '默认',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: AppTheme.primaryColor,
                            fontSize: 10,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Flexible(child: Text(prompt.name)),
                  ],
                ),
              );
            }).toList(),
            onChanged: (promptId) {
              if (mounted) {
                setState(() {
                  _selectedPrompts[integration] = promptId!;
                });
              }
            },
          ),
        ],
      ),
    );
  }
  
  Widget _buildErrorWidget() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.errorColor.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.errorColor.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          Icon(
            Icons.error_outline,
            color: AppTheme.errorColor,
            size: 16,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _error!,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: AppTheme.errorColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
  
  Widget _buildActionButtons() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        TextButton(
          onPressed: _isProcessing ? null : () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        const SizedBox(width: 12),
        ElevatedButton(
          onPressed: _isProcessing ? null : _startProcessing,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppTheme.primaryColor,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          ),
          child: _isProcessing
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    color: Colors.white,
                    strokeWidth: 2,
                  ),
                )
              : const Text(
                  '开始处理',
                  style: TextStyle(color: Colors.white),
                ),
        ),
      ],
    );
  }
}
