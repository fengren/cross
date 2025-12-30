import 'dart:async';
import 'package:flutter/material.dart';
import '../models/shared_content.dart';
import '../models/app_config.dart';
import '../services/ai_service.dart';
import '../services/prompt_service.dart';
import '../services/integration_service.dart';
import '../services/config_service.dart';
import '../services/notion_service.dart';
import '../services/local_storage_service.dart';
import '../theme/app_theme.dart';

/// 审核对话框
class ReviewDialog extends StatefulWidget {
  final SharedContent content;
  final List<String> selectedIntegrations;
  final Map<String, String> selectedPrompts;
  final AppConfig appConfig;
  
  const ReviewDialog({
    super.key,
    required this.content,
    required this.selectedIntegrations,
    required this.selectedPrompts,
    required this.appConfig,
  });
  
  @override
  State<ReviewDialog> createState() => _ReviewDialogState();
}

class _ReviewDialogState extends State<ReviewDialog> with SingleTickerProviderStateMixin {
  final ConfigService _configService = ConfigService();
  final PromptService _promptService = PromptService();
  final LocalStorageService _storageService = LocalStorageService();
  
  late TextEditingController _contentController;
  late TabController _tabController;
  bool _isStreaming = false;
  bool _isRegenerating = false;
  bool _isPublishing = false;
  String _streamedContent = '';
  String? _error;
  bool _hasHistoricalContent = false;
  StreamSubscription<String>? _streamSubscription;
  
  @override
  void initState() {
    super.initState();
    _contentController = TextEditingController();
    _tabController = TabController(length: 2, vsync: this);
    _initializeContent(); // 初始化内容（优先显示历史内容）
  }
  
  @override
  void dispose() {
    _streamSubscription?.cancel();
    _contentController.dispose();
    _tabController.dispose();
    super.dispose();
  }
  
  /// 初始化内容（优先显示历史内容）
  Future<void> _initializeContent() async {
    // 检查是否有历史 AI 处理内容
    if (widget.content.aiProcessedContent != null && widget.content.aiProcessedContent!.isNotEmpty) {
      setState(() {
        _contentController.text = widget.content.aiProcessedContent!;
        _streamedContent = widget.content.aiProcessedContent!;
        _hasHistoricalContent = true;
      });
      print('显示历史 AI 处理内容');
    } else {
      // 没有历史内容，开始新的 AI 处理
      print('没有历史内容，开始新的 AI 处理');
      await _startStreamingAI();
    }
  }
  
  /// 开始流式AI处理
  Future<void> _startStreamingAI() async {
    if (widget.selectedIntegrations.isEmpty) return;
    
    setState(() {
      _isStreaming = true;
      _streamedContent = '';
      _error = null;
    });
    
    try {
      final config = widget.appConfig;
      final promptId = widget.selectedPrompts[widget.selectedIntegrations.first] ?? '';
      final prompts = await _promptService.getPromptsByIntegration(widget.selectedIntegrations.first);
      final prompt = prompts.firstWhere((p) => p.id == promptId);
      
      final stream = AIService.processContentStream(
        content: widget.content,
        prompt: prompt.content,
        aiConfig: config.aiConfig,
      );
      
      _streamSubscription = stream.listen(
        (chunk) {
          if (mounted) {
            setState(() {
              _streamedContent += chunk;
              _contentController.text = _streamedContent;
            });
          }
        },
        onDone: () async {
          if (mounted && _streamedContent.isNotEmpty) {
            // AI 处理完成，保存结果到本地存储
            try {
              await _storageService.updateAIProcessedContent(
                widget.content.id, 
                _streamedContent
              );
              print('AI 处理内容已保存到本地存储');
            } catch (e) {
              print('保存 AI 处理内容失败: $e');
              // 即使保存失败，也不影响用户继续使用
            }
            
            setState(() {
              _isStreaming = false;
              _hasHistoricalContent = true;
            });
          }
        },
        onError: (e) {
          if (mounted) {
            setState(() {
              _isStreaming = false;
              _error = 'AI处理失败: $e';
            });
          }
        },
      );
    } catch (e) {
      if (mounted) {
        setState(() {
          _isStreaming = false;
          _error = 'AI处理失败: $e';
        });
      }
    }
  }

  /// 重新生成内容
  Future<void> _regenerateContent() async {
    await _streamSubscription?.cancel();
    
    setState(() {
      _streamedContent = '';
      _contentController.text = '';
      _hasHistoricalContent = false;
      _error = null;
    });
    
    await _startStreamingAI();
  }
  
  /// 发布内容
  Future<void> _publishContent() async {
    if (mounted) {
      setState(() {
        _isPublishing = true;
        _error = null;
      });
    }
    
    try {
      final finalContent = _contentController.text.trim();
      
      final publishRecords = await IntegrationService.publishToIntegrations(
        content: widget.content,
        processedContent: finalContent,
        integrationNames: widget.selectedIntegrations,
        appConfig: widget.appConfig,
      );
      
      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('成功发布到 ${publishRecords.length} 个平台'),
            backgroundColor: AppTheme.successColor,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        String errorMessage = '发布失败';
        
        // 处理不同类型的错误
        if (e is NotionException) {
          errorMessage = 'Notion 发布失败：${e.message}';
        } else if (e is Exception) {
          errorMessage = '发布失败：${e.toString()}';
        } else {
          errorMessage = '发布失败：未知错误';
        }
        
        setState(() {
          _error = errorMessage;
          _isPublishing = false;
        });
      }
    }
  }
  
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('审核内容'),
        backgroundColor: Theme.of(context).appBarTheme.backgroundColor,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.close),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
      body: Column(
        children: [
          _buildHeader(),
          const SizedBox(height: 16),
          _buildTabBar(),
          const SizedBox(height: 16),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildProcessedContent(),
                _buildOriginalContent(),
              ],
            ),
          ),
          if (_error != null) ...[
            _buildErrorWidget(),
            const SizedBox(height: 16),
          ],
          _buildActionButtons(),
        ],
      ),
    );
  }
  
  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              gradient: AppTheme.primaryGradient,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.rate_review,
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
                  '请检查AI处理结果，可以编辑或重新生成',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).textTheme.bodyMedium?.color?.withOpacity(0.7),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: widget.selectedIntegrations.map((integration) {
                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppTheme.primaryColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        integration,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppTheme.primaryColor,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
  
  Widget _buildTabBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: Theme.of(context).dividerColor.withOpacity(0.2),
          ),
        ),
        child: TabBar(
          controller: _tabController,
          indicator: BoxDecoration(
            color: AppTheme.primaryColor,
            borderRadius: BorderRadius.circular(10),
          ),
          indicatorSize: TabBarIndicatorSize.tab,
          dividerColor: Colors.transparent,
          labelColor: Colors.white,
          unselectedLabelColor: Theme.of(context).textTheme.bodyMedium?.color,
          labelStyle: const TextStyle(fontWeight: FontWeight.w600),
          tabs: const [
            Tab(
              icon: Icon(Icons.auto_awesome, size: 18),
              text: 'AI处理结果',
            ),
            Tab(
              icon: Icon(Icons.article_outlined, size: 18),
              text: '原始内容',
            ),
          ],
        ),
      ),
    );
  }
  
  Widget _buildOriginalContent() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.article_outlined,
                color: AppTheme.primaryColor,
                size: 18,
              ),
              const SizedBox(width: 8),
              Text(
                '原始内容',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: Theme.of(context).dividerColor.withOpacity(0.2),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (widget.content.text != null && widget.content.text!.isNotEmpty) ...[
                  Text(
                    '文本内容:',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w500,
                      color: Theme.of(context).textTheme.bodySmall?.color?.withOpacity(0.7),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    widget.content.text!,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 16),
                ],
                if (widget.content.images.isNotEmpty) ...[
                  Text(
                    '图片信息:',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w500,
                      color: Theme.of(context).textTheme.bodySmall?.color?.withOpacity(0.7),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '包含 ${widget.content.images.length} 张图片',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 16),
                ],
                Text(
                  '来源: ${widget.content.sourceApp}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).textTheme.bodySmall?.color?.withOpacity(0.7),
                  ),
                ),
                Text(
                  '时间: ${_formatDateTime(widget.content.receivedAt)}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).textTheme.bodySmall?.color?.withOpacity(0.7),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
  
  Widget _buildProcessedContent() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.auto_awesome,
                color: AppTheme.accentColor,
                size: 18,
              ),
              const SizedBox(width: 8),
              Text(
                'AI 处理结果',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (_hasHistoricalContent) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.blue.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.blue.withOpacity(0.3)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.history,
                        size: 12,
                        color: Colors.blue,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '历史内容',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Colors.blue,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const Spacer(),
              IconButton(
                onPressed: _isRegenerating ? null : _regenerateContent,
                icon: _isRegenerating
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh),
                tooltip: _hasHistoricalContent ? '重新生成新内容' : '重新生成',
              ),
            ],
          ),
          const SizedBox(height: 16),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: AppTheme.accentColor.withOpacity(0.3),
              width: 2,
            ),
          ),
          child: TextField(
            controller: _contentController,
            maxLines: null,
            minLines: 12,
            textAlignVertical: TextAlignVertical.top,
            style: Theme.of(context).textTheme.bodyMedium,
            decoration: const InputDecoration(
              hintText: 'AI处理后的内容将显示在这里，您可以进行编辑...',
              border: InputBorder.none,
              contentPadding: EdgeInsets.zero,
            ),
          ),
        ),
        if (_isStreaming)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              children: [
                SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: 8),
                Text('正在生成内容...', style: TextStyle(color: Colors.grey)),
              ],
            ),
          ),
        ],
      ),
    );
  }
  
  Widget _buildErrorWidget() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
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
      ),
    );
  }
  
  Widget _buildActionButtons() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          TextButton(
            onPressed: _isPublishing ? null : () => Navigator.of(context).pop(),
            child: const Text('取消'),
          ),
          const SizedBox(width: 12),
          ElevatedButton(
            onPressed: _isPublishing ? null : _publishContent,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.successColor,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            ),
            child: _isPublishing
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 2,
                    ),
                  )
                : const Text(
                    '确认发布',
                    style: TextStyle(color: Colors.white),
                  ),
          ),
        ],
      ),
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
