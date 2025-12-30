import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import '../models/shared_content.dart';
import '../models/app_config.dart';

/// Jira 服务异常类
class JiraException implements Exception {
  final String message;
  
  const JiraException(this.message);
  
  @override
  String toString() => 'JiraException: $message';
}

/// Jira 项目信息
class JiraProject {
  final String key;
  final String name;
  final String projectTypeKey;
  final String? description;
  
  const JiraProject({
    required this.key,
    required this.name,
    required this.projectTypeKey,
    this.description,
  });
  
  factory JiraProject.fromJson(Map<String, dynamic> json) {
    return JiraProject(
      key: json['key'] as String,
      name: json['name'] as String,
      projectTypeKey: json['projectTypeKey'] as String,
      description: json['description'] as String?,
    );
  }
}

/// Jira Issue 类型信息
class JiraIssueType {
  final String id;
  final String name;
  final String description;
  final bool isSubtask;
  
  const JiraIssueType({
    required this.id,
    required this.name,
    required this.description,
    required this.isSubtask,
  });
  
  factory JiraIssueType.fromJson(Map<String, dynamic> json) {
    return JiraIssueType(
      id: json['id'] as String,
      name: json['name'] as String,
      description: json['description'] as String? ?? '',
      isSubtask: json['subtask'] as bool? ?? false,
    );
  }
}

/// Jira 集成服务
class JiraService {
  static const String _tag = 'JiraService';
  
  // 重试配置
  static const int _maxRetries = 3;
  static const Duration _retryDelay = Duration(seconds: 2);
  static const Duration _requestTimeout = Duration(seconds: 30);
  
  /// 检查 Jira 实例支持的认证方式
  static Future<Map<String, dynamic>> checkAuthMethods(IntegrationConfig jiraConfig) async {
    print('$_tag: ========== 检查 Jira 认证方式 ==========');
    
    final baseUrl = jiraConfig.baseUrl.trim();
    if (!baseUrl.startsWith('http://') && !baseUrl.startsWith('https://')) {
      final correctedUrl = 'https://$baseUrl';
      print('$_tag: 自动添加 HTTPS 协议: $correctedUrl');
    }
    
    final url = Uri.parse('$baseUrl/rest/api/3/myself');
    
    try {
      final client = http.Client();
      try {
        // 尝试无认证请求
        print('$_tag: 🔍 尝试无认证请求...');
        final response = await client.get(url).timeout(_requestTimeout);
        
        print('$_tag: 无认证响应状态: ${response.statusCode}');
        print('$_tag: 响应头: ${response.headers}');
        
        return {
          'statusCode': response.statusCode,
          'headers': response.headers,
          'body': response.body,
          'supportsBasicAuth': false,
          'authMethods': _analyzeAuthHeaders(response.headers),
        };
      } finally {
        client.close();
      }
    } catch (e) {
      print('$_tag: 检查认证方式时出错: $e');
      return {
        'error': e.toString(),
        'supportsBasicAuth': false,
      };
    }
  }
  
  /// 分析认证头信息
  static List<String> _analyzeAuthHeaders(Map<String, String> headers) {
    final authMethods = <String>[];
    
    // 检查 WWW-Authenticate 头
    final wwwAuth = headers['www-authenticate'];
    if (wwwAuth != null) {
      print('$_tag: WWW-Authenticate: $wwwAuth');
      if (wwwAuth.toLowerCase().contains('basic')) {
        authMethods.add('Basic Authentication');
      }
      if (wwwAuth.toLowerCase().contains('bearer')) {
        authMethods.add('Bearer Token');
      }
      if (wwwAuth.toLowerCase().contains('oauth')) {
        authMethods.add('OAuth 2.0');
      }
    }
    
    // 检查其他认证相关头
    if (headers.containsKey('x-authentication-denied-reason')) {
      authMethods.add('Custom Authentication');
    }
    
    return authMethods;
  }

  /// 使用 Bearer Token 测试 Jira 连接
  static Future<bool> testConnectionBearer(IntegrationConfig jiraConfig) async {
    print('$_tag: ========== 开始 Bearer Token Jira 连接测试 ==========');
    
    // 检查是否有 Bearer Token 配置
    final bearerToken = jiraConfig.additionalSettings['bearerToken'] as String? ?? '';
    
    if (bearerToken.isEmpty) {
      print('$_tag: ❌ 缺少 Bearer Token');
      return false;
    }
    
    final baseUrl = jiraConfig.baseUrl.trim();
    final url = Uri.parse('$baseUrl/rest/api/3/myself');
    
    try {
      final client = http.Client();
      try {
        final response = await client.get(
          url,
          headers: {
            'Authorization': 'Bearer $bearerToken',
            'Accept': 'application/json',
          },
        ).timeout(_requestTimeout);
        
        print('$_tag: Bearer Token 响应状态: ${response.statusCode}');
        print('$_tag: 响应头: ${response.headers}');
        print('$_tag: 响应内容: ${response.body}');
        
        if (response.statusCode == 200) {
          print('$_tag: ✅ Bearer Token 连接成功！');
          return true;
        } else {
          print('$_tag: ❌ Bearer Token 连接失败: ${response.body}');
          return false;
        }
      } finally {
        client.close();
      }
    } catch (e) {
      print('$_tag: Bearer Token 连接异常: $e');
      return false;
    }
  }

  /// 测试 Jira 连接
  static Future<bool> testConnection(IntegrationConfig jiraConfig) async {
    print('$_tag: ========== 开始 Jira 连接测试 ==========');
    print('$_tag: 配置验证状态: ${jiraConfig.isValid}');
    print('$_tag: 配置启用状态: ${jiraConfig.enabled}');
    
    if (!jiraConfig.isValid) {
      print('$_tag: ❌ Jira 配置无效，检查以下字段:');
      print('$_tag:   - Base URL: "${jiraConfig.baseUrl}"');
      print('$_tag:   - Bearer Token 长度: ${(jiraConfig.additionalSettings['bearerToken'] as String?)?.length ?? 0}');
      print('$_tag:   - 项目Key: "${jiraConfig.additionalSettings['projectKey']}"');
      return false;
    }
    
    // 确保 Base URL 格式正确
    String baseUrl = jiraConfig.baseUrl.trim();
    print('$_tag: 原始 Base URL: "$baseUrl"');
    
    if (!baseUrl.startsWith('http://') && !baseUrl.startsWith('https://')) {
      baseUrl = 'https://$baseUrl';
      print('$_tag: 自动添加 HTTPS 协议: "$baseUrl"');
    }
    if (baseUrl.endsWith('/')) {
      baseUrl = baseUrl.substring(0, baseUrl.length - 1);
      print('$_tag: 移除末尾斜杠: "$baseUrl"');
    }
    
    final url = Uri.parse('$baseUrl/rest/api/3/myself');
    final authHeader = _buildAuthHeader(jiraConfig);
    
    print('$_tag: 最终 Base URL: "$baseUrl"');
    print('$_tag: 完整请求 URL: "$url"');
    print('$_tag: 认证头长度: ${authHeader.length}');
    
    // 使用重试机制测试连接
    for (int attempt = 1; attempt <= _maxRetries; attempt++) {
      try {
        print('$_tag: 🔄 尝试连接 (第 $attempt/$_maxRetries 次)');
        print('$_tag: 请求头: Authorization=${authHeader.substring(0, 20)}..., Accept=application/json');
        
        final client = http.Client();
        try {
          final stopwatch = Stopwatch()..start();
          final response = await client
              .get(
                url,
                headers: {
                  'Authorization': authHeader,
                  'Accept': 'application/json',
                },
              )
              .timeout(_requestTimeout);
          stopwatch.stop();
          
          print('$_tag: 📊 响应统计:');
          print('$_tag:   - 状态码: ${response.statusCode}');
          print('$_tag:   - 响应时间: ${stopwatch.elapsedMilliseconds}ms');
          print('$_tag:   - 响应头: ${response.headers}');
          print('$_tag:   - 响应体长度: ${response.body.length}');
          
               if (response.statusCode == 200) {
                 print('$_tag: ✅ 连接测试成功！');
                 print('$_tag: 响应内容: ${response.body}');
                 return true;
               } else {
                 final errorMessage = _parseJiraError(response);
                 print('$_tag: ❌ 连接测试失败:');
                 print('$_tag:   - HTTP 状态码: ${response.statusCode}');
                 print('$_tag:   - 错误详情: $errorMessage');
                 print('$_tag:   - 完整响应: ${response.body}');
                 print('$_tag:   - 请求 URL: $url');
                 print('$_tag:   - 认证头前缀: ${authHeader.substring(0, 20)}...');

                 // 检查是否有验证码挑战
                 final authDeniedReason = response.headers['x-authentication-denied-reason'];
                 if (authDeniedReason != null) {
                   print('$_tag: 🔒 认证被拒绝原因: $authDeniedReason');
                   if (authDeniedReason.contains('CAPTCHA_CHALLENGE')) {
                     print('$_tag: ⚠️  检测到验证码挑战！');
                     print('$_tag:   - 请先在浏览器中访问 Jira 并完成验证码验证');
                     print('$_tag:   - 或者尝试使用 API Token 而不是密码');
                     print('$_tag:   - 登录 URL: ${response.headers['login-url'] ?? '未知'}');
                   }
                 }

                 // 检查是否禁用了 Basic Authentication
                 if (response.body.contains('Basic Authentication has been disabled')) {
                   print('$_tag: ⚠️  检测到 Basic Authentication 被禁用！');
                   print('$_tag:   - 建议使用 Bearer Token 认证');
                   print('$_tag:   - 请在设置中配置 Bearer Token');
                 }

                 // 检查认证失败的具体原因
                 if (response.statusCode == 401) {
                   final bearerToken = jiraConfig.additionalSettings['bearerToken'] as String? ?? '';
                   
                   print('$_tag: 🔐 认证失败分析:');
                   print('$_tag:   - Bearer Token 长度: ${bearerToken.length} 字符');
                   print('$_tag:   - Bearer Token 格式: ${bearerToken.startsWith('ATATT') ? '✅ 正确格式' : '❌ 可能不是有效的 Bearer Token'}');
                   print('$_tag:   - 建议检查:');
                   print('$_tag:     1. Bearer Token 是否从正确的 Jira 实例生成');
                   print('$_tag:     2. Bearer Token 是否已过期');
                   print('$_tag:     3. Bearer Token 是否有足够的权限访问 Jira API');
                 }

                 // 根据状态码提供具体建议
                 _logStatusCodeAdvice(response.statusCode);
                 return false;
               }
        } finally {
          client.close();
        }
      } catch (e) {
        print('$_tag: ❌ 第 $attempt 次连接测试异常: $e');
        print('$_tag: 异常类型: ${e.runtimeType}');
        
        // 如果是最后一次尝试，返回失败
        if (attempt == _maxRetries) {
          print('$_tag: ❌ 已达到最大重试次数，连接失败');
          return false;
        }
        
        // 如果不是网络错误，直接返回失败
        if (!_isRetryableError(e)) {
          print('$_tag: ❌ 不可重试的错误，停止尝试');
          return false;
        }
        
        // 等待后重试
        print('$_tag: ⏳ 等待 ${_retryDelay.inSeconds} 秒后重试...');
        await Future.delayed(_retryDelay);
      }
    }
    
    print('$_tag: ❌ 所有重试尝试均失败');
    return false;
  }
  
  /// 获取用户可访问的项目列表
  static Future<List<JiraProject>> getProjects(IntegrationConfig jiraConfig) async {
    if (!jiraConfig.isValid) {
      throw JiraException('Jira 配置无效：请检查 Bearer Token 和 Base URL');
    }
    
    final url = Uri.parse('${jiraConfig.baseUrl}/rest/api/3/project/search');
    final authHeader = _buildAuthHeader(jiraConfig);
    
    for (int attempt = 1; attempt <= _maxRetries; attempt++) {
      try {
        print('$_tag: 获取项目列表 (第 $attempt 次)');
        
        final client = http.Client();
        try {
          final response = await client
              .get(
                url,
                headers: {
                  'Authorization': authHeader,
                  'Accept': 'application/json',
                },
              )
              .timeout(_requestTimeout);
          
          if (response.statusCode == 200) {
            final responseData = jsonDecode(response.body) as Map<String, dynamic>;
            final projectsData = responseData['values'] as List<dynamic>;
            
            final projects = projectsData
                .map((project) => JiraProject.fromJson(project as Map<String, dynamic>))
                .toList();
            
            print('$_tag: 成功获取 ${projects.length} 个项目');
            return projects;
          } else {
            final errorMessage = _parseJiraError(response);
            throw JiraException('获取项目列表失败: $errorMessage');
          }
        } finally {
          client.close();
        }
      } catch (e) {
        print('$_tag: 第 $attempt 次获取项目列表失败: $e');
        
        // 如果是最后一次尝试，抛出异常
        if (attempt == _maxRetries) {
          throw _handleJiraError(e);
        }
        
        // 如果不是网络错误，直接抛出
        if (!_isRetryableError(e)) {
          throw _handleJiraError(e);
        }
        
        // 等待后重试
        await Future.delayed(_retryDelay);
      }
    }
    
    throw JiraException('获取项目列表失败：已达到最大重试次数');
  }
  
  /// 获取项目支持的 Issue 类型
  static Future<List<JiraIssueType>> getIssueTypes(
    IntegrationConfig jiraConfig,
    String projectKey,
  ) async {
    if (!jiraConfig.isValid) {
      throw JiraException('Jira 配置无效：请检查 Bearer Token 和 Base URL');
    }
    
    final url = Uri.parse('${jiraConfig.baseUrl}/rest/api/3/project/$projectKey');
    final authHeader = _buildAuthHeader(jiraConfig);
    
    for (int attempt = 1; attempt <= _maxRetries; attempt++) {
      try {
        print('$_tag: 获取项目 $projectKey 的 Issue 类型 (第 $attempt 次)');
        
        final client = http.Client();
        try {
          final response = await client
              .get(
                url,
                headers: {
                  'Authorization': authHeader,
                  'Accept': 'application/json',
                },
              )
              .timeout(_requestTimeout);
          
          if (response.statusCode == 200) {
            final responseData = jsonDecode(response.body) as Map<String, dynamic>;
            final issueTypesData = responseData['issueTypes'] as List<dynamic>;
            
            final issueTypes = issueTypesData
                .map((type) => JiraIssueType.fromJson(type as Map<String, dynamic>))
                .where((type) => !type.isSubtask) // 只返回非子任务类型
                .toList();
            
            print('$_tag: 成功获取 ${issueTypes.length} 个 Issue 类型');
            return issueTypes;
          } else {
            final errorMessage = _parseJiraError(response);
            throw JiraException('获取 Issue 类型失败: $errorMessage');
          }
        } finally {
          client.close();
        }
      } catch (e) {
        print('$_tag: 第 $attempt 次获取 Issue 类型失败: $e');
        
        // 如果是最后一次尝试，抛出异常
        if (attempt == _maxRetries) {
          throw _handleJiraError(e);
        }
        
        // 如果不是网络错误，直接抛出
        if (!_isRetryableError(e)) {
          throw _handleJiraError(e);
        }
        
        // 等待后重试
        await Future.delayed(_retryDelay);
      }
    }
    
    throw JiraException('获取 Issue 类型失败：已达到最大重试次数');
  }
  
  /// 发布内容到 Jira
  static Future<PublishRecord> publishToJira({
    required SharedContent content,
    required String processedContent,
    required IntegrationConfig jiraConfig,
  }) async {
    print('$_tag: 开始发布到 Jira');
    
    if (!jiraConfig.isValid) {
      throw JiraException('Jira 配置无效：请检查 Bearer Token、Base URL 和项目配置');
    }
    
    final projectKey = jiraConfig.additionalSettings['projectKey'] as String?;
    final issueType = jiraConfig.additionalSettings['issueType'] as String? ?? 'Task';
    
    if (projectKey == null || projectKey.isEmpty) {
      throw JiraException('Jira 项目未配置：请在设置中选择默认项目');
    }
    
    final url = Uri.parse('${jiraConfig.baseUrl}/rest/api/3/issue');
    final authHeader = _buildAuthHeader(jiraConfig);
    
    // 构建 Issue 数据
    final issueData = _buildIssueData(content, processedContent, projectKey, issueType);
    
    // 使用重试机制
    for (int attempt = 1; attempt <= _maxRetries; attempt++) {
      try {
        print('$_tag: 尝试创建 Issue (第 $attempt 次)');
        
        final response = await _makeHttpRequest(
          url: url,
          headers: {
            'Content-Type': 'application/json',
            'Authorization': authHeader,
            'Accept': 'application/json',
          },
          body: jsonEncode(issueData),
        );
        
        if (response.statusCode == 201) {
          final responseData = jsonDecode(response.body) as Map<String, dynamic>;
          final issueKey = responseData['key'] as String;
          final issueUrl = '${jiraConfig.baseUrl}/browse/$issueKey';
          
          print('$_tag: 发布成功，Issue Key: $issueKey');
          
          return PublishRecord(
            integrationName: 'Jira',
            publishedAt: DateTime.now(),
            pageId: issueKey,
            pageUrl: issueUrl,
          );
        } else {
          final errorMessage = _parseJiraError(response);
          throw JiraException('Jira API 调用失败: $errorMessage');
        }
      } catch (e) {
        print('$_tag: 第 $attempt 次尝试失败: $e');
        
        // 如果是最后一次尝试，抛出异常
        if (attempt == _maxRetries) {
          throw _handleJiraError(e);
        }
        
        // 如果不是网络错误，直接抛出
        if (!_isRetryableError(e)) {
          throw _handleJiraError(e);
        }
        
        // 等待后重试
        print('$_tag: 等待 ${_retryDelay.inSeconds} 秒后重试...');
        await Future.delayed(_retryDelay);
      }
    }
    
    throw JiraException('发布失败：已达到最大重试次数');
  }
  
  /// 构建 Issue 数据
  static Map<String, dynamic> _buildIssueData(
    SharedContent content,
    String processedContent,
    String projectKey,
    String issueType,
  ) {
    // 生成标题
    final title = _generateTitle(content);
    
    // 构建描述内容（ADF 格式）
    final description = _buildDescription(content, processedContent);
    
    return {
      'fields': {
        'project': {'key': projectKey},
        'summary': title,
        'description': description,
        'issuetype': {'name': issueType},
      }
    };
  }
  
  /// 生成 Issue 标题
  static String _generateTitle(SharedContent content) {
    final text = content.text ?? '';
    if (text.isNotEmpty) {
      // 取前100个字符作为标题
      final title = text.length > 100 ? '${text.substring(0, 100)}...' : text;
      return title.replaceAll('\n', ' ').trim();
    }
    
    if (content.images.isNotEmpty) {
      return '图片分享 (${content.images.length}张) - ${content.sourceApp}';
    }
    
    return '分享内容 - ${content.sourceApp}';
  }
  
  /// 构建描述内容（ADF 格式）
  static Map<String, dynamic> _buildDescription(
    SharedContent content,
    String processedContent,
  ) {
    final contentBlocks = <Map<String, dynamic>>[];
    
    // 原始内容部分
    if (content.text != null && content.text!.isNotEmpty) {
      contentBlocks.add({
        'type': 'heading',
        'attrs': {'level': 2},
        'content': [
          {
            'type': 'text',
            'text': '原始内容',
          }
        ]
      });
      
      contentBlocks.add({
        'type': 'paragraph',
        'content': [
          {
            'type': 'text',
            'text': content.text!,
          }
        ]
      });
    }
    
    // 图片信息
    if (content.images.isNotEmpty) {
      contentBlocks.add({
        'type': 'paragraph',
        'content': [
          {
            'type': 'text',
            'text': '包含 ${content.images.length} 张图片',
          }
        ]
      });
    }
    
    // 分隔线
    contentBlocks.add({'type': 'rule'});
    
    // AI 处理结果
    contentBlocks.add({
      'type': 'heading',
      'attrs': {'level': 2},
      'content': [
        {
          'type': 'text',
          'text': 'AI 处理结果',
        }
      ]
    });
    
    contentBlocks.add({
      'type': 'paragraph',
      'content': [
        {
          'type': 'text',
          'text': processedContent,
        }
      ]
    });
    
    // 元数据
    contentBlocks.add({'type': 'rule'});
    
    contentBlocks.add({
      'type': 'paragraph',
      'content': [
        {
          'type': 'text',
          'text': '来源应用: ${content.sourceApp}',
        }
      ]
    });
    
    contentBlocks.add({
      'type': 'paragraph',
      'content': [
        {
          'type': 'text',
          'text': '接收时间: ${content.receivedAt.toLocal().toString()}',
        }
      ]
    });
    
    return {
      'type': 'doc',
      'version': 1,
      'content': contentBlocks,
    };
  }
  
  /// 构建认证头
  static String _buildAuthHeader(IntegrationConfig jiraConfig) {
    print('$_tag: 🔐 构建认证头...');

    final bearerToken = jiraConfig.additionalSettings['bearerToken'] as String? ?? '';

    print('$_tag: 认证信息:');
    print('$_tag:   - Bearer Token: "${'*' * bearerToken.length}" (长度: ${bearerToken.length})');
    print('$_tag:   - Bearer Token 是否为空: ${bearerToken.isEmpty}');

    if (bearerToken.isEmpty) {
      print('$_tag: ⚠️  警告 - Bearer Token 为空，认证将失败');
      return 'Bearer '; // 返回空的认证头
    }

    final authHeader = 'Bearer $bearerToken';
    print('$_tag: 完整认证头: "$authHeader"');

    return authHeader;
  }
  
  /// 根据状态码提供建议
  static void _logStatusCodeAdvice(int statusCode) {
    print('$_tag: 💡 状态码 ${statusCode} 建议:');

    switch (statusCode) {
      case 401:
        print('$_tag:   - 认证失败，请检查 Bearer Token');
        print('$_tag:   - 确保 Bearer Token 有效且未过期');
        print('$_tag:   - 检查 Bearer Token 是否有足够的权限访问 Jira API');
        print('$_tag:   - 确认 Jira 实例支持 Bearer Token 认证');
        break;
      case 403:
        print('$_tag:   - 权限不足，用户可能没有访问权限');
        print('$_tag:   - 检查用户是否有访问 Jira 的权限');
        print('$_tag:   - 确认 Jira 实例配置正确');
        print('$_tag:   - 如果出现验证码挑战，请先在浏览器中登录 Jira');
        print('$_tag:   - 或者尝试使用 API Token 而不是密码');
        break;
      case 404:
        print('$_tag:   - 请求的资源不存在');
        print('$_tag:   - 检查 Base URL 是否正确');
        print('$_tag:   - 确认 Jira 实例是否支持 REST API v3');
        break;
      case 500:
        print('$_tag:   - 服务器内部错误');
        print('$_tag:   - 可能是 Jira 服务器问题，请稍后重试');
        break;
      case 502:
      case 503:
      case 504:
        print('$_tag:   - 服务器暂时不可用');
        print('$_tag:   - 请稍后重试或联系管理员');
        break;
      default:
        print('$_tag:   - 未知错误，请检查网络连接和 Jira 实例状态');
    }
  }
  
  /// 执行 HTTP 请求（带超时）
  static Future<http.Response> _makeHttpRequest({
    required Uri url,
    required Map<String, String> headers,
    String? body,
  }) async {
    final client = http.Client();
    try {
      return await client
          .post(url, headers: headers, body: body)
          .timeout(_requestTimeout);
    } finally {
      client.close();
    }
  }
  
  /// 判断错误是否可重试
  static bool _isRetryableError(dynamic error) {
    if (error is SocketException) {
      return true; // 网络连接错误可重试
    }
    if (error is HttpException) {
      return true; // HTTP 错误可重试
    }
    if (error is http.ClientException) {
      return true; // 客户端错误可重试
    }
    if (error is TimeoutException) {
      return true; // 超时错误可重试
    }
    return false; // 其他错误不重试
  }
  
  /// 处理 Jira 错误
  static JiraException _handleJiraError(dynamic error) {
    if (error is SocketException) {
      return JiraException(
        '网络连接失败：请检查网络连接或稍后重试\n'
        '错误详情：${error.message}',
      );
    }
    if (error is HttpException) {
      return JiraException(
        'HTTP 请求失败：${error.message}',
      );
    }
    if (error is http.ClientException) {
      return JiraException(
        '客户端请求失败：${error.message}',
      );
    }
    if (error is TimeoutException) {
      return JiraException(
        '请求超时：请检查网络连接或稍后重试',
      );
    }
    if (error is JiraException) {
      return error;
    }
    return JiraException('未知错误：${error.toString()}');
  }
  
  /// 解析 Jira API 错误响应
  static String _parseJiraError(http.Response response) {
    try {
      final errorData = jsonDecode(response.body) as Map<String, dynamic>;
      final errorMessages = errorData['errorMessages'] as List<dynamic>?;
      final errors = errorData['errors'] as Map<String, dynamic>?;
      
      if (errorMessages != null && errorMessages.isNotEmpty) {
        return errorMessages.join('; ');
      }
      
      if (errors != null && errors.isNotEmpty) {
        return errors.values.join('; ');
      }
    } catch (e) {
      // 解析失败，使用原始响应
    }
    
    return 'HTTP ${response.statusCode}: ${response.body}';
  }
}
