import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'dart:io';
import '../models/chat_message.dart';

/// 聊天记录展示组件
class ChatDisplayWidget extends StatelessWidget {
  final List<ChatMessage> messages;
  final String? title;
  
  const ChatDisplayWidget({
    super.key,
    required this.messages,
    this.title,
  });
  
  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (title != null) ..._buildHeader(context),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: messages.length,
            itemBuilder: (context, index) {
              return _buildMessageItem(context, messages[index]);
            },
          ),
        ),
      ],
    );
  }
  
  List<Widget> _buildHeader(BuildContext context) {
    return [
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Theme.of(context).primaryColor.withValues(alpha: 0.1),
          border: Border(
            bottom: BorderSide(
              color: Theme.of(context).dividerColor,
              width: 1,
            ),
          ),
        ),
        child: Text(
          title!,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    ];
  }
  
  Widget _buildMessageItem(BuildContext context, ChatMessage message) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 头像
          _buildAvatar(context, message),
          const SizedBox(width: 12),
          // 消息内容
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 发送者和时间
                _buildMessageHeader(context, message),
                const SizedBox(height: 4),
                // 消息内容
                _buildMessageContent(context, message),
              ],
            ),
          ),
        ],
      ),
    );
  }
  
  Widget _buildAvatar(BuildContext context, ChatMessage message) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: message.isFromMe 
            ? Theme.of(context).primaryColor 
            : Colors.grey[400],
        borderRadius: BorderRadius.circular(20),
      ),
      child: Center(
        child: Text(
          message.senderName?.isNotEmpty == true 
              ? message.senderName![0].toUpperCase()
              : '?',
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
      ),
    );
  }
  
  Widget _buildMessageHeader(BuildContext context, ChatMessage message) {
    return Row(
      children: [
        Text(
          message.senderName ?? '未知用户',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w600,
            color: message.isFromMe 
                ? Theme.of(context).primaryColor 
                : Colors.grey[700],
          ),
        ),
        const SizedBox(width: 8),
        Text(
          _formatTime(message.timestamp),
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: Colors.grey[500],
          ),
        ),
      ],
    );
  }
  
  Widget _buildMessageContent(BuildContext context, ChatMessage message) {
    switch (message.type) {
      case ChatMessageType.text:
        return _buildTextMessage(context, message);
      case ChatMessageType.image:
        return _buildImageMessage(context, message);
      case ChatMessageType.mixed:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildTextMessage(context, message),
            const SizedBox(height: 8),
            _buildImageMessage(context, message),
          ],
        );
    }
  }
  
  Widget _buildTextMessage(BuildContext context, ChatMessage message) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: message.isFromMe 
            ? Theme.of(context).primaryColor.withValues(alpha: 0.1)
            : Colors.grey[100],
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: message.isFromMe 
              ? Theme.of(context).primaryColor.withValues(alpha: 0.3)
              : Colors.grey[300]!,
          width: 1,
        ),
      ),
      child: Text(
        message.content,
        style: Theme.of(context).textTheme.bodyMedium,
      ),
    );
  }
  
  Widget _buildImageMessage(BuildContext context, ChatMessage message) {
    return Container(
      constraints: const BoxConstraints(
        maxWidth: 200,
        maxHeight: 200,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: _buildImage(message.imageUrl),
      ),
    );
  }
  
  Widget _buildImage(String? imageUrl) {
    if (imageUrl == null || imageUrl.isEmpty) {
      return Container(
        width: 100,
        height: 100,
        color: Colors.grey[300],
        child: const Icon(
          Icons.image_not_supported,
          color: Colors.grey,
          size: 40,
        ),
      );
    }
    
    // 判断是本地文件还是网络图片
    if (imageUrl.startsWith('http')) {
      return CachedNetworkImage(
        imageUrl: imageUrl,
        fit: BoxFit.cover,
        placeholder: (context, url) => Container(
          width: 100,
          height: 100,
          color: Colors.grey[200],
          child: const Center(
            child: CircularProgressIndicator(),
          ),
        ),
        errorWidget: (context, url, error) => Container(
          width: 100,
          height: 100,
          color: Colors.grey[300],
          child: const Icon(
            Icons.error,
            color: Colors.red,
            size: 40,
          ),
        ),
      );
    } else {
      // 本地文件
      final file = File(imageUrl);
      if (file.existsSync()) {
        return Image.file(
          file,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) {
            return Container(
              width: 100,
              height: 100,
              color: Colors.grey[300],
              child: const Icon(
                Icons.error,
                color: Colors.red,
                size: 40,
              ),
            );
          },
        );
      } else {
        return Container(
          width: 100,
          height: 100,
          color: Colors.grey[300],
          child: const Icon(
            Icons.image_not_supported,
            color: Colors.grey,
            size: 40,
          ),
        );
      }
    }
  }
  
  String _formatTime(DateTime timestamp) {
    final now = DateTime.now();
    final difference = now.difference(timestamp);
    
    if (difference.inDays == 0) {
      // 今天，显示时间
      return '${timestamp.hour.toString().padLeft(2, '0')}:${timestamp.minute.toString().padLeft(2, '0')}';
    } else if (difference.inDays == 1) {
      // 昨天
      return '昨天 ${timestamp.hour.toString().padLeft(2, '0')}:${timestamp.minute.toString().padLeft(2, '0')}';
    } else if (difference.inDays < 7) {
      // 一周内
      const weekdays = ['周日', '周一', '周二', '周三', '周四', '周五', '周六'];
      return '${weekdays[timestamp.weekday % 7]} ${timestamp.hour.toString().padLeft(2, '0')}:${timestamp.minute.toString().padLeft(2, '0')}';
    } else {
      // 超过一周，显示日期
      return '${timestamp.month}/${timestamp.day} ${timestamp.hour.toString().padLeft(2, '0')}:${timestamp.minute.toString().padLeft(2, '0')}';
    }
  }
}