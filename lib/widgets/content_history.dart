import 'dart:io';
import 'package:flutter/material.dart';
import '../models/shared_content.dart';
import '../theme/app_theme.dart';
import 'loading_widget.dart';

/// 内容历史记录组件
class ContentHistory extends StatelessWidget {
  final List<SharedContent> sharedContents;
  final Function(SharedContent) onContentSelected;
  final Function(SharedContent)? onContentDeleted;
  
  const ContentHistory({
    super.key,
    required this.sharedContents,
    required this.onContentSelected,
    this.onContentDeleted,
  });
  
  @override
  Widget build(BuildContext context) {
    if (sharedContents.isEmpty) {
      return _buildEmptyState(context);
    }
    
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: ListView.builder(
        itemCount: sharedContents.length,
        itemBuilder: (context, index) {
          final content = sharedContents[index];
          return _buildContentCard(context, content, index);
        },
      ),
    );
  }

  
  Widget _buildEmptyState(BuildContext context) {
    return EmptyStateWidget(
      icon: Icons.share,
      title: '暂无分享内容',
      subtitle: '当您接收到分享内容时，\n它们会显示在这里',
      actionText: '了解如何使用',
      onAction: () {
        // 显示使用说明功能待实现
      },
    );
  }
  
  /// 构建状态标签组
  List<Widget> _buildStatusLabels(BuildContext context, SharedContent content) {
    final labels = <Widget>[];
    
    // AI 总结状态标签
    if (content.aiProcessedContent != null && content.aiProcessedContent!.isNotEmpty) {
      final lastProcessed = content.lastProcessedAt;
      final tooltip = lastProcessed != null 
          ? 'AI 总结于 ${_formatDateTime(lastProcessed)}'
          : '已通过 AI 处理';
      
      labels.add(_buildStatusLabel(
        context,
        icon: Icons.auto_awesome,
        text: '已总结',
        color: Colors.green,
        tooltip: tooltip,
      ));
    }
    
    // 发布状态标签
    if (content.publishedTo.isNotEmpty) {
      // 显示已发布的平台
      final platforms = content.publishedTo.map((record) => record.integrationName).toSet();
      final latestPublish = content.publishedTo.isNotEmpty 
          ? content.publishedTo.reduce((a, b) => a.publishedAt.isAfter(b.publishedAt) ? a : b)
          : null;
      
      String text;
      String tooltip;
      
      if (platforms.length == 1) {
        text = '已发布到${platforms.first}';
        tooltip = latestPublish != null 
            ? '发布于 ${_formatDateTime(latestPublish.publishedAt)}'
            : '已发布';
      } else {
        text = '已发布(${platforms.length}个平台)';
        tooltip = latestPublish != null 
            ? '最新发布于 ${_formatDateTime(latestPublish.publishedAt)}'
            : '已发布到多个平台';
      }
      
      labels.add(_buildStatusLabel(
        context,
        icon: Icons.publish,
        text: text,
        color: Colors.blue,
        tooltip: tooltip,
      ));
    } else if (content.publishStatus == PublishStatus.publishing) {
      labels.add(_buildStatusLabel(
        context,
        icon: Icons.sync,
        text: '发布中',
        color: Colors.orange,
        tooltip: '正在发布到配置的平台...',
      ));
    } else if (content.publishStatus == PublishStatus.failed) {
      labels.add(_buildStatusLabel(
        context,
        icon: Icons.error_outline,
        text: '发布失败',
        color: Colors.red,
        tooltip: '发布过程中出现错误，请重试',
      ));
    }
    
    return labels;
  }
  
  /// 构建单个状态标签
  Widget _buildStatusLabel(
    BuildContext context, {
    required IconData icon,
    required String text,
    required Color color,
    String? tooltip,
  }) {
    Widget labelWidget = Container(
      margin: const EdgeInsets.only(right: 6),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 12,
            color: color,
          ),
          const SizedBox(width: 4),
          Text(
            text,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w600,
              fontSize: 10,
            ),
          ),
        ],
      ),
    );
    
    if (tooltip != null) {
      return Tooltip(
        message: tooltip,
        child: labelWidget,
      );
    }
    
    return labelWidget;
  }
  
  /// 格式化日期时间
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
  
  Widget _buildContentCard(BuildContext context, SharedContent content, int index) {
    return Dismissible(
      key: Key(content.id),
      direction: DismissDirection.endToStart,
      background: _buildDeleteBackground(context),
      confirmDismiss: (direction) => _showDeleteConfirmation(context, content),
      onDismissed: (direction) {
        if (onContentDeleted != null) {
          onContentDeleted!(content);
        }
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 15,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => onContentSelected(content),
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 头部信息
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: _getSourceAppColor(content.sourceApp).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        _getSourceAppIcon(content.sourceApp),
                        color: _getSourceAppColor(content.sourceApp),
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            content.sourceApp,
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            _formatDateTime(content.receivedAt),
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: Theme.of(context).textTheme.bodySmall?.color?.withOpacity(0.7),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Row(
                      children: [
                        // 状态标签组
                        ..._buildStatusLabels(context, content),
                        const SizedBox(width: 8),
                        // 序号
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                          decoration: BoxDecoration(
                            color: AppTheme.primaryColor.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '#${index + 1}',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: AppTheme.primaryColor,
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                
                // 内容预览
                if (content.text != null && content.text!.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Theme.of(context).inputDecorationTheme.fillColor,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      content.text!,
                      style: Theme.of(context).textTheme.bodyMedium,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
                
                // 图片预览
                if (content.images.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  _buildImagePreview(content),
                ],
                
                // 底部信息
                const SizedBox(height: 8),
                Row(
                  children: [
                    if (content.images.isNotEmpty) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                        decoration: BoxDecoration(
                          color: AppTheme.accentColor.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.image,
                              size: 12,
                              color: AppTheme.accentColor,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              '${content.images.length}',
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: AppTheme.accentColor,
                                fontWeight: FontWeight.w500,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                    ],
                    const Spacer(),
                    Icon(
                      Icons.arrow_forward_ios,
                      size: 14,
                      color: Theme.of(context).textTheme.bodySmall?.color?.withOpacity(0.5),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  }

  /// 构建删除背景
  Widget _buildDeleteBackground(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: Colors.red,
        borderRadius: BorderRadius.circular(16),
      ),
      alignment: Alignment.centerRight,
      padding: const EdgeInsets.only(right: 20),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.delete_outline,
            color: Colors.white,
            size: 28,
          ),
          const SizedBox(height: 4),
          Text(
            '删除',
            style: TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  /// 显示删除确认对话框
  Future<bool?> _showDeleteConfirmation(BuildContext context, SharedContent content) {
    return showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.red.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  Icons.delete_outline,
                  color: Colors.red,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              const Text('确认删除'),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('您确定要删除这条分享内容吗？'),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: Theme.of(context).dividerColor,
                    width: 1,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          _getSourceAppIcon(content.sourceApp),
                          size: 16,
                          color: _getSourceAppColor(content.sourceApp),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          content.sourceApp,
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          _formatDateTime(content.receivedAt),
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Theme.of(context).textTheme.bodySmall?.color?.withOpacity(0.7),
                          ),
                        ),
                      ],
                    ),
                    if (content.text != null && content.text!.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        content.text!,
                        style: Theme.of(context).textTheme.bodySmall,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    if (content.images.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        '包含 ${content.images.length} 张图片',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).textTheme.bodySmall?.color?.withOpacity(0.7),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '此操作无法撤销',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Colors.red,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('取消'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: const Text('删除'),
            ),
          ],
        );
      },
    );
  }

  Widget _buildImagePreview(SharedContent content) {
    return Container(
      height: 60,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: content.images.length > 3 ? 3 : content.images.length,
        itemBuilder: (context, index) {
          final image = content.images[index];
          return Container(
            width: 60,
            margin: const EdgeInsets.only(right: 6),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              image: DecorationImage(
                image: FileImage(File(image.localPath)),
                fit: BoxFit.cover,
              ),
            ),
            child: index == 2 && content.images.length > 3
                ? Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      color: Colors.black.withOpacity(0.5),
                    ),
                    child: Center(
                      child: Text(
                        '+${content.images.length - 3}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  )
                : null,
          );
        },
      ),
    );
  }

  IconData _getSourceAppIcon(String sourceApp) {
    switch (sourceApp.toLowerCase()) {
      case 'wechat':
      case '微信':
        return Icons.chat;
      case 'whatsapp':
        return Icons.chat_bubble;
      case 'telegram':
        return Icons.send;
      case 'twitter':
        return Icons.alternate_email;
      case 'instagram':
        return Icons.camera_alt;
      case 'browser':
      case 'safari':
      case 'chrome':
        return Icons.web;
      case 'photos':
      case '相册':
        return Icons.photo_library;
      default:
        return Icons.share;
    }
  }

  Color _getSourceAppColor(String sourceApp) {
    switch (sourceApp.toLowerCase()) {
      case 'wechat':
      case '微信':
        return const Color(0xFF07C160);
      case 'whatsapp':
        return const Color(0xFF25D366);
      case 'telegram':
        return const Color(0xFF0088CC);
      case 'twitter':
        return const Color(0xFF1DA1F2);
      case 'instagram':
        return const Color(0xFFE4405F);
      case 'browser':
      case 'safari':
      case 'chrome':
        return const Color(0xFF4285F4);
      case 'photos':
      case '相册':
        return const Color(0xFFFF6B6B);
      default:
        return AppTheme.primaryColor;
    }
  }

}