import 'package:flutter/material.dart';
import '../models/shared_content.dart';
import '../services/local_storage_service.dart';

/// 分享历史列表组件
class ShareHistoryListWidget extends StatefulWidget {
  final Function(ShareHistory)? onHistoryTap;
  final Function(ShareHistory)? onHistoryDelete;
  
  const ShareHistoryListWidget({
    super.key,
    this.onHistoryTap,
    this.onHistoryDelete,
  });
  
  @override
  State<ShareHistoryListWidget> createState() => _ShareHistoryListWidgetState();
}

class _ShareHistoryListWidgetState extends State<ShareHistoryListWidget> {
  final LocalStorageService _storageService = LocalStorageServiceImpl();
  List<ShareHistory> _histories = [];
  bool _isLoading = true;
  String? _error;
  
  @override
  void initState() {
    super.initState();
    _loadHistories();
  }
  
  Future<void> _loadHistories() async {
    try {
      setState(() {
        _isLoading = true;
        _error = null;
      });
      
      final histories = await _storageService.getShareHistory();
      
      setState(() {
        _histories = histories;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = '加载历史记录失败: $e';
        _isLoading = false;
      });
    }
  }
  
  Future<void> _deleteHistory(ShareHistory history) async {
    try {
      await _storageService.deleteShareHistory(history.id);
      
      setState(() {
        _histories.removeWhere((h) => h.id == history.id);
      });
      
      widget.onHistoryDelete?.call(history);
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('删除成功'),
            duration: Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('删除失败: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    }
  }
  
  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }
    
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.error_outline,
              size: 64,
              color: Colors.grey[400],
            ),
            const SizedBox(height: 16),
            Text(
              _error!,
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                color: Colors.grey[600],
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _loadHistories,
              child: const Text('重试'),
            ),
          ],
        ),
      );
    }
    
    if (_histories.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.inbox_outlined,
              size: 64,
              color: Colors.grey[400],
            ),
            const SizedBox(height: 16),
            Text(
              '暂无分享记录',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: Colors.grey[600],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '从其他应用分享内容到此应用后，记录将显示在这里',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Colors.grey[500],
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }
    
    return RefreshIndicator(
      onRefresh: _loadHistories,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _histories.length,
        itemBuilder: (context, index) {
          final history = _histories[index];
          return _buildHistoryItem(context, history);
        },
      ),
    );
  }
  
  Widget _buildHistoryItem(BuildContext context, ShareHistory history) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 2,
      child: InkWell(
        onTap: () => widget.onHistoryTap?.call(history),
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              // 图标
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: Theme.of(context).primaryColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Icon(
                  _getHistoryIcon(history),
                  color: Theme.of(context).primaryColor,
                  size: 24,
                ),
              ),
              const SizedBox(width: 16),
              // 内容
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      history.title,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(
                          Icons.access_time,
                          size: 14,
                          color: Colors.grey[500],
                        ),
                        const SizedBox(width: 4),
                        Text(
                          history.formattedDate,
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Colors.grey[500],
                          ),
                        ),
                        const SizedBox(width: 16),
                        if (history.messageCount > 0) ...[
                          Icon(
                            Icons.chat_bubble_outline,
                            size: 14,
                            color: Colors.grey[500],
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '${history.messageCount}条',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: Colors.grey[500],
                            ),
                          ),
                        ],
                        if (history.imageCount > 0) ...[
                          const SizedBox(width: 16),
                          Icon(
                            Icons.image_outlined,
                            size: 14,
                            color: Colors.grey[500],
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '${history.imageCount}张',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: Colors.grey[500],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              // 删除按钮
              IconButton(
                onPressed: () => _showDeleteConfirmDialog(context, history),
                icon: Icon(
                  Icons.delete_outline,
                  color: Colors.grey[400],
                ),
                tooltip: '删除',
              ),
            ],
          ),
        ),
      ),
    );
  }
  
  IconData _getHistoryIcon(ShareHistory history) {
    if (history.imageCount > 0 && history.messageCount > 0) {
      return Icons.chat_bubble_outline; // 混合内容
    } else if (history.imageCount > 0) {
      return Icons.image_outlined; // 只有图片
    } else {
      return Icons.text_snippet_outlined; // 只有文本
    }
  }
  
  void _showDeleteConfirmDialog(BuildContext context, ShareHistory history) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('确认删除'),
          content: Text('确定要删除「${history.title}」吗？此操作不可撤销。'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('取消'),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                _deleteHistory(history);
              },
              style: TextButton.styleFrom(
                foregroundColor: Colors.red,
              ),
              child: const Text('删除'),
            ),
          ],
        );
      },
    );
  }
}