import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/shared_content.dart';

/// 邮件服务 - 处理邮件相关的分享和发送功能
class MailService {
  static const String _tag = 'MailService';
  static const MethodChannel _methodChannel = MethodChannel('com.craft.cross/mail_intent');
  
  final StreamController<SharedContent> _mailContentController = 
      StreamController<SharedContent>.broadcast();
  
  Stream<SharedContent> get mailContentStream => _mailContentController.stream;

  void initialize() {
    debugPrint('$_tag: 开始初始化 MailService');
    
    // 设置原生方法处理器
    _methodChannel.setMethodCallHandler(_handleNativeMethodCall);
    debugPrint('$_tag: MailService 初始化完成');
  }

  /// 处理原生方法调用
  Future<dynamic> _handleNativeMethodCall(MethodCall call) async {
    debugPrint('$_tag: 接收到邮件方法调用: ${call.method}');
    
    try {
      switch (call.method) {
        case 'onMailReceived':
          final Map<String, dynamic> data = Map<String, dynamic>.from(call.arguments);
          await _handleMailData(data);
          break;
        case 'onMailtoReceived':
          final Map<String, dynamic> data = Map<String, dynamic>.from(call.arguments);
          await _handleMailtoData(data);
          break;
        default:
          debugPrint('$_tag: Unknown mail method: ${call.method}');
      }
    } catch (e) {
      debugPrint('$_tag: Error handling mail method call: $e');
    }
  }

  /// 处理邮件数据
  Future<void> _handleMailData(Map<String, dynamic> data) async {
    try {
      debugPrint('$_tag: ========== 开始处理邮件数据 ==========');
      debugPrint('$_tag: 邮件数据: $data');
      
      final String? subject = data['subject'] as String?;
      final String? body = data['body'] as String?;
      final String? from = data['from'] as String?;
      final String? to = data['to'] as String?;
      final List<dynamic>? attachments = data['attachments'] as List<dynamic>?;
      
      // 创建邮件内容
      final SharedContent content = SharedContent(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        text: _formatMailContent(subject, body, from, to),
        images: _processAttachments(attachments),
        receivedAt: DateTime.now(),
        sourceApp: '邮件',
        localDirectory: 'mail_${DateTime.now().millisecondsSinceEpoch}',
      );
      
      debugPrint('$_tag: 创建的邮件内容: ${content.toString()}');
      _mailContentController.add(content);
      debugPrint('$_tag: ========== 邮件数据处理完成 ==========');
    } catch (e) {
      debugPrint('$_tag: Error processing mail data: $e');
    }
  }

  /// 处理mailto链接数据
  Future<void> _handleMailtoData(Map<String, dynamic> data) async {
    try {
      debugPrint('$_tag: ========== 开始处理mailto数据 ==========');
      debugPrint('$_tag: mailto数据: $data');
      
      final String? to = data['to'] as String?;
      final String? subject = data['subject'] as String?;
      final String? body = data['body'] as String?;
      final String? cc = data['cc'] as String?;
      final String? bcc = data['bcc'] as String?;
      
      // 创建邮件内容
      final SharedContent content = SharedContent(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        text: _formatMailtoContent(to, subject, body, cc, bcc),
        images: [],
        receivedAt: DateTime.now(),
        sourceApp: 'mailto链接',
        localDirectory: 'mailto_${DateTime.now().millisecondsSinceEpoch}',
      );
      
      debugPrint('$_tag: 创建的mailto内容: ${content.toString()}');
      _mailContentController.add(content);
      debugPrint('$_tag: ========== mailto数据处理完成 ==========');
    } catch (e) {
      debugPrint('$_tag: Error processing mailto data: $e');
    }
  }

  /// 格式化邮件内容
  String _formatMailContent(String? subject, String? body, String? from, String? to) {
    final buffer = StringBuffer();
    
    if (subject != null && subject.isNotEmpty) {
      buffer.writeln('主题: $subject');
    }
    
    if (from != null && from.isNotEmpty) {
      buffer.writeln('发件人: $from');
    }
    
    if (to != null && to.isNotEmpty) {
      buffer.writeln('收件人: $to');
    }
    
    if (body != null && body.isNotEmpty) {
      buffer.writeln('\n内容:');
      buffer.writeln(body);
    }
    
    return buffer.toString();
  }

  /// 格式化mailto内容
  String _formatMailtoContent(String? to, String? subject, String? body, String? cc, String? bcc) {
    final buffer = StringBuffer();
    
    if (to != null && to.isNotEmpty) {
      buffer.writeln('收件人: $to');
    }
    
    if (cc != null && cc.isNotEmpty) {
      buffer.writeln('抄送: $cc');
    }
    
    if (bcc != null && bcc.isNotEmpty) {
      buffer.writeln('密送: $bcc');
    }
    
    if (subject != null && subject.isNotEmpty) {
      buffer.writeln('主题: $subject');
    }
    
    if (body != null && body.isNotEmpty) {
      buffer.writeln('\n内容:');
      buffer.writeln(body);
    }
    
    return buffer.toString();
  }

  /// 处理邮件附件
  List<SharedImage> _processAttachments(List<dynamic>? attachments) {
    if (attachments == null) return [];
    
    return attachments.map((attachment) {
      if (attachment is Map<String, dynamic>) {
        return SharedImage(
          uri: attachment['uri'] as String? ?? '',
          localPath: attachment['path'] as String? ?? '',
        );
      }
      return SharedImage(uri: attachment.toString(), localPath: '');
    }).toList();
  }

  /// 发送邮件
  Future<bool> sendMail({
    String? to,
    String? subject,
    String? body,
    String? cc,
    String? bcc,
    List<String>? attachments,
  }) async {
    try {
      debugPrint('$_tag: ========== 开始发送邮件 ==========');
      debugPrint('$_tag: 收件人: $to');
      debugPrint('$_tag: 主题: $subject');
      
      // 构建mailto URL
      final Uri mailtoUri = _buildMailtoUri(
        to: to,
        subject: subject,
        body: body,
        cc: cc,
        bcc: bcc,
      );
      
      debugPrint('$_tag: mailto URI: $mailtoUri');
      
      // 启动邮件客户端
      if (await canLaunchUrl(mailtoUri)) {
        await launchUrl(mailtoUri);
        debugPrint('$_tag: 邮件客户端启动成功');
        return true;
      } else {
        debugPrint('$_tag: 无法启动邮件客户端');
        return false;
      }
    } catch (e) {
      debugPrint('$_tag: Error sending mail: $e');
      return false;
    }
  }

  /// 构建mailto URI
  Uri _buildMailtoUri({
    String? to,
    String? subject,
    String? body,
    String? cc,
    String? bcc,
  }) {
    final Map<String, String> queryParams = {};
    
    if (subject != null && subject.isNotEmpty) {
      queryParams['subject'] = subject;
    }
    
    if (body != null && body.isNotEmpty) {
      queryParams['body'] = body;
    }
    
    if (cc != null && cc.isNotEmpty) {
      queryParams['cc'] = cc;
    }
    
    if (bcc != null && bcc.isNotEmpty) {
      queryParams['bcc'] = bcc;
    }
    
    return Uri(
      scheme: 'mailto',
      path: to ?? '',
      query: queryParams.isNotEmpty ? queryParams.entries
          .map((e) => '${Uri.encodeComponent(e.key)}=${Uri.encodeComponent(e.value)}')
          .join('&') : null,
    );
  }

  /// 检查初始邮件内容
  Future<SharedContent?> checkInitialMailContent() async {
    try {
      if (kIsWeb) {
        debugPrint('$_tag: Web platform, no initial mail content');
        return null;
      }

      try {
        debugPrint('$_tag: Requesting initial mail content from native channel');
        final result = await _methodChannel.invokeMethod('getInitialMailContent');
        debugPrint('$_tag: Initial mail content request result: $result');
      } catch (e) {
        debugPrint('$_tag: No initial mail content from native channel: $e');
      }
      
      return null;
    } catch (e) {
      debugPrint('$_tag: Error checking initial mail content: $e');
      return null;
    }
  }

  /// 释放资源
  void dispose() {
    _mailContentController.close();
    debugPrint('$_tag: MailService disposed');
  }
}
