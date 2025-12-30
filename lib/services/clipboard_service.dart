import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import '../models/shared_content.dart';

/// 剪切板服务 - 处理剪切板内容导入
class ClipboardService {
  static const String _tag = 'ClipboardService';
  
  final StreamController<SharedContent> _clipboardContentController = 
      StreamController<SharedContent>.broadcast();
  
  Stream<SharedContent> get clipboardContentStream => _clipboardContentController.stream;

  /// 检查剪切板是否有内容
  Future<bool> hasClipboardContent() async {
    try {
      debugPrint('$_tag: 检查剪切板是否有内容');
      final ClipboardData? data = await Clipboard.getData(Clipboard.kTextPlain);
      final bool hasContent = data?.text != null && data!.text!.isNotEmpty;
      debugPrint('$_tag: 剪切板内容检查结果: $hasContent');
      if (hasContent) {
        debugPrint('$_tag: 剪切板内容长度: ${data.text!.length}');
      }
      return hasContent;
    } catch (e) {
      debugPrint('$_tag: Error checking clipboard: $e');
      debugPrint('$_tag: Error stack trace: ${StackTrace.current}');
      return false;
    }
  }

  /// 获取剪切板文本内容
  Future<String?> getClipboardText() async {
    try {
      debugPrint('$_tag: 获取剪切板文本内容');
      final ClipboardData? data = await Clipboard.getData(Clipboard.kTextPlain);
      final String? text = data?.text;
      debugPrint('$_tag: 剪切板文本内容: ${text != null ? "有内容，长度: ${text.length}" : "无内容"}');
      return text;
    } catch (e) {
      debugPrint('$_tag: Error getting clipboard text: $e');
      debugPrint('$_tag: Error stack trace: ${StackTrace.current}');
      return null;
    }
  }

  /// 从剪切板导入内容
  Future<SharedContent?> importFromClipboard() async {
    try {
      debugPrint('$_tag: ========== 开始从剪切板导入内容 ==========');
      
      // 检查剪切板是否有内容
      if (!await hasClipboardContent()) {
        debugPrint('$_tag: 剪切板为空');
        return null;
      }
      
      // 获取剪切板文本
      final String? text = await getClipboardText();
      if (text == null || text.isEmpty) {
        debugPrint('$_tag: 剪切板文本为空');
        return null;
      }
      
      debugPrint('$_tag: 剪切板内容: $text');
      
      // 创建SharedContent对象
      final SharedContent content = SharedContent(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        text: text,
        images: [],
        receivedAt: DateTime.now(),
        sourceApp: '剪切板',
        localDirectory: 'clipboard_${DateTime.now().millisecondsSinceEpoch}',
      );
      
      debugPrint('$_tag: 创建的剪切板内容: ${content.toString()}');
      
      // 发送到流
      _clipboardContentController.add(content);
      
      debugPrint('$_tag: ========== 剪切板内容导入完成 ==========');
      return content;
    } catch (e) {
      debugPrint('$_tag: Error importing from clipboard: $e');
      return null;
    }
  }

  /// 设置剪切板内容
  Future<void> setClipboardText(String text) async {
    try {
      await Clipboard.setData(ClipboardData(text: text));
      debugPrint('$_tag: 剪切板内容已设置: $text');
    } catch (e) {
      debugPrint('$_tag: Error setting clipboard text: $e');
    }
  }

  /// 清空剪切板
  Future<void> clearClipboard() async {
    try {
      await Clipboard.setData(const ClipboardData(text: ''));
      debugPrint('$_tag: 剪切板已清空');
    } catch (e) {
      debugPrint('$_tag: Error clearing clipboard: $e');
    }
  }

  /// 获取剪切板内容预览（用于显示在UI中）
  Future<String> getClipboardPreview({int maxLength = 50}) async {
    try {
      final String? text = await getClipboardText();
      if (text == null || text.isEmpty) {
        return '剪切板为空';
      }
      
      if (text.length <= maxLength) {
        return text;
      }
      
      return '${text.substring(0, maxLength)}...';
    } catch (e) {
      debugPrint('$_tag: Error getting clipboard preview: $e');
      return '无法读取剪切板';
    }
  }

  /// 检查剪切板内容类型
  Future<String> getClipboardContentType() async {
    try {
      final String? text = await getClipboardText();
      if (text == null || text.isEmpty) {
        return 'empty';
      }
      
      // 简单的类型检测
      if (text.startsWith('http://') || text.startsWith('https://')) {
        return 'url';
      } else if (text.contains('@') && text.contains('.')) {
        return 'email';
      } else if (text.length > 100) {
        return 'long_text';
      } else {
        return 'text';
      }
    } catch (e) {
      debugPrint('$_tag: Error detecting clipboard content type: $e');
      return 'unknown';
    }
  }

  /// 释放资源
  void dispose() {
    _clipboardContentController.close();
    debugPrint('$_tag: ClipboardService disposed');
  }
}
