import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../models/prompt_template.dart';
import '../services/prompt_service.dart';
import '../theme/app_theme.dart';

/// 提示词管理对话框
class PromptManagementDialog extends StatefulWidget {
  final String integrationName;
  
  const PromptManagementDialog({
    super.key,
    required this.integrationName,
  });
  
  @override
  State<PromptManagementDialog> createState() => _PromptManagementDialogState();
}

class _PromptManagementDialogState extends State<PromptManagementDialog> {
  final PromptService _promptService = PromptService();
  
  List<PromptTemplate> _prompts = [];
  bool _isLoading = true;
  String? _error;
  
  @override
  void initState() {
    super.initState();
    _loadPrompts();
  }
  
  /// 加载提示词
  Future<void> _loadPrompts() async {
    try {
      final prompts = await _promptService.getPromptsByIntegration(widget.integrationName);
      setState(() {
        _prompts = prompts;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = '加载提示词失败: $e';
        _isLoading = false;
      });
    }
  }
  
  /// 创建新提示词
  Future<void> _createPrompt() async {
    final result = await _showPromptEditor();
    if (result != null) {
      await _loadPrompts();
    }
  }
  
  /// 编辑提示词
  Future<void> _editPrompt(PromptTemplate prompt) async {
    final result = await _showPromptEditor(prompt: prompt);
    if (result != null) {
      await _loadPrompts();
    }
  }
  
  /// 复制提示词
  Future<void> _duplicatePrompt(PromptTemplate prompt) async {
    try {
      final newName = '${prompt.name} (副本)';
      await _promptService.duplicatePrompt(prompt.id, newName);
      await _loadPrompts();
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('提示词已复制'),
            backgroundColor: AppTheme.successColor,
          ),
        );
      }
    } catch (e) {
      _showError('复制失败: $e');
    }
  }
  
  /// 删除提示词
  Future<void> _deletePrompt(PromptTemplate prompt) async {
    if (prompt.isDefault) {
      _showError('不能删除默认提示词');
      return;
    }
    
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除提示词'),
        content: Text('确定要删除提示词 "${prompt.name}" 吗？此操作不可撤销。'),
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
            child: const Text('删除'),
          ),
        ],
      ),
    );
    
    if (confirmed == true) {
      try {
        await _promptService.deletePrompt(prompt.id);
        await _loadPrompts();
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('提示词已删除'),
              backgroundColor: AppTheme.successColor,
            ),
          );
        }
      } catch (e) {
        _showError('删除失败: $e');
      }
    }
  }
  
  /// 设置默认提示词
  Future<void> _setDefaultPrompt(PromptTemplate prompt) async {
    try {
      await _promptService.setDefaultPrompt(prompt.id);
      await _loadPrompts();
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('已设置为默认提示词'),
            backgroundColor: AppTheme.successColor,
          ),
        );
      }
    } catch (e) {
      _showError('设置失败: $e');
    }
  }
  
  /// 显示提示词编辑器
  Future<PromptTemplate?> _showPromptEditor({PromptTemplate? prompt}) async {
    return await showDialog<PromptTemplate>(
      context: context,
      builder: (context) => PromptEditorDialog(
        integrationName: widget.integrationName,
        prompt: prompt,
      ),
    );
  }
  
  /// 显示错误
  void _showError(String message) {
    setState(() {
      _error = message;
    });
  }
  
  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
      child: Container(
        width: 800,
        height: 600,
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(),
            const SizedBox(height: 20),
            if (_error != null) ...[
              _buildErrorWidget(),
              const SizedBox(height: 16),
            ],
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _buildPromptsList(),
            ),
            const SizedBox(height: 20),
            _buildActionButtons(),
          ],
        ),
      ),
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
            Icons.auto_fix_high,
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
                '管理提示词 - ${widget.integrationName}',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                '创建和管理AI提示词场景',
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
  
  Widget _buildPromptsList() {
    if (_prompts.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.auto_fix_high_outlined,
              size: 64,
              color: Theme.of(context).textTheme.bodyMedium?.color?.withOpacity(0.3),
            ),
            const SizedBox(height: 16),
            Text(
              '暂无提示词',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: Theme.of(context).textTheme.bodyMedium?.color?.withOpacity(0.5),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '点击"新建"按钮创建第一个提示词',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).textTheme.bodyMedium?.color?.withOpacity(0.5),
              ),
            ),
          ],
        ),
      );
    }
    
    return ListView.builder(
      itemCount: _prompts.length,
      itemBuilder: (context, index) {
        final prompt = _prompts[index];
        return _buildPromptCard(prompt);
      },
    );
  }
  
  Widget _buildPromptCard(PromptTemplate prompt) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: prompt.isDefault 
              ? AppTheme.primaryColor.withOpacity(0.3)
              : Theme.of(context).dividerColor.withOpacity(0.2),
          width: prompt.isDefault ? 2 : 1,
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
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    if (prompt.isDefault) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppTheme.primaryColor.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '默认',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: AppTheme.primaryColor,
                            fontWeight: FontWeight.w600,
                            fontSize: 10,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Expanded(
                      child: Text(
                        prompt.name,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                onSelected: (action) {
                  switch (action) {
                    case 'edit':
                      _editPrompt(prompt);
                      break;
                    case 'duplicate':
                      _duplicatePrompt(prompt);
                      break;
                    case 'set_default':
                      _setDefaultPrompt(prompt);
                      break;
                    case 'delete':
                      _deletePrompt(prompt);
                      break;
                  }
                },
                itemBuilder: (context) => [
                  const PopupMenuItem(
                    value: 'edit',
                    child: Row(
                      children: [
                        Icon(Icons.edit, size: 16),
                        SizedBox(width: 8),
                        Text('编辑'),
                      ],
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'duplicate',
                    child: Row(
                      children: [
                        Icon(Icons.copy, size: 16),
                        SizedBox(width: 8),
                        Text('复制'),
                      ],
                    ),
                  ),
                  if (!prompt.isDefault)
                    const PopupMenuItem(
                      value: 'set_default',
                      child: Row(
                        children: [
                          Icon(Icons.star, size: 16),
                          SizedBox(width: 8),
                          Text('设为默认'),
                        ],
                      ),
                    ),
                  if (!prompt.isDefault)
                    const PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        children: [
                          Icon(Icons.delete, size: 16, color: AppTheme.errorColor),
                          SizedBox(width: 8),
                          Text('删除', style: TextStyle(color: AppTheme.errorColor)),
                        ],
                      ),
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            prompt.content,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).textTheme.bodyMedium?.color?.withOpacity(0.8),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Text(
                '创建时间: ${_formatDateTime(prompt.createdAt)}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).textTheme.bodySmall?.color?.withOpacity(0.6),
                ),
              ),
              const Spacer(),
              if (prompt.updatedAt != prompt.createdAt)
                Text(
                  '已修改',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppTheme.warningColor,
                    fontWeight: FontWeight.w500,
                  ),
                ),
            ],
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
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('关闭'),
        ),
        const SizedBox(width: 12),
        ElevatedButton.icon(
          onPressed: _createPrompt,
          icon: const Icon(Icons.add, size: 18),
          label: const Text('新建'),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppTheme.primaryColor,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          ),
        ),
      ],
    );
  }
  
  String _formatDateTime(DateTime dateTime) {
    final now = DateTime.now();
    final difference = now.difference(dateTime);
    
    if (difference.inDays > 0) {
      return '${difference.inDays}天前';
    } else if (difference.inHours > 0) {
      return '${difference.inHours}小时前';
    } else if (difference.inMinutes > 0) {
      return '${difference.inMinutes}分钟前';
    } else {
      return '刚刚';
    }
  }
}

/// 提示词编辑器对话框
class PromptEditorDialog extends StatefulWidget {
  final String integrationName;
  final PromptTemplate? prompt;
  
  const PromptEditorDialog({
    super.key,
    required this.integrationName,
    this.prompt,
  });
  
  @override
  State<PromptEditorDialog> createState() => _PromptEditorDialogState();
}

class _PromptEditorDialogState extends State<PromptEditorDialog> {
  final PromptService _promptService = PromptService();
  final Uuid _uuid = const Uuid();
  
  late TextEditingController _nameController;
  late TextEditingController _contentController;
  bool _isSaving = false;
  
  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.prompt?.name ?? '');
    _contentController = TextEditingController(text: widget.prompt?.content ?? '');
  }
  
  @override
  void dispose() {
    _nameController.dispose();
    _contentController.dispose();
    super.dispose();
  }
  
  /// 保存提示词
  Future<void> _savePrompt() async {
    if (_nameController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('请输入提示词名称'),
          backgroundColor: AppTheme.errorColor,
        ),
      );
      return;
    }
    
    if (_contentController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('请输入提示词内容'),
          backgroundColor: AppTheme.errorColor,
        ),
      );
      return;
    }
    
    setState(() {
      _isSaving = true;
    });
    
    try {
      final now = DateTime.now();
      final prompt = PromptTemplate(
        id: widget.prompt?.id ?? _uuid.v4(),
        name: _nameController.text.trim(),
        content: _contentController.text.trim(),
        integrationName: widget.integrationName,
        isDefault: widget.prompt?.isDefault ?? false,
        createdAt: widget.prompt?.createdAt ?? now,
        updatedAt: now,
      );
      
      await _promptService.savePrompt(prompt);
      
      if (mounted) {
        Navigator.of(context).pop(prompt);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('保存失败: $e'),
            backgroundColor: AppTheme.errorColor,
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
  
  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
      child: Container(
        width: 600,
        height: 500,
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.edit,
                  color: AppTheme.primaryColor,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Text(
                  widget.prompt == null ? '新建提示词' : '编辑提示词',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Spacer(),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: '提示词名称',
                border: OutlineInputBorder(),
                hintText: '例如：会议记录、技术文档、创意写作',
              ),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: TextField(
                controller: _contentController,
                maxLines: null,
                expands: true,
                textAlignVertical: TextAlignVertical.top,
                decoration: const InputDecoration(
                  labelText: '提示词内容',
                  border: OutlineInputBorder(),
                  hintText: '请输入AI提示词内容，使用 {content} 作为内容占位符...',
                ),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: _isSaving ? null : () => Navigator.of(context).pop(),
                  child: const Text('取消'),
                ),
                const SizedBox(width: 12),
                ElevatedButton(
                  onPressed: _isSaving ? null : _savePrompt,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryColor,
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  ),
                  child: _isSaving
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : const Text(
                          '保存',
                          style: TextStyle(color: Colors.white),
                        ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
