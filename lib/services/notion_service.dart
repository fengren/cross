import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import '../models/shared_content.dart';
import '../models/app_config.dart';

/// Notion 服务异常类
class NotionException implements Exception {
  final String message;
  
  const NotionException(this.message);
  
  @override
  String toString() => 'NotionException: $message';
}

/// Notion 集成服务
class NotionService {
  static const String _tag = 'NotionService';
  
  // 重试配置
  static const int _maxRetries = 3;
  static const Duration _retryDelay = Duration(seconds: 2);
  static const Duration _requestTimeout = Duration(seconds: 30);
  
  /// 发布内容到 Notion
  static Future<PublishRecord> publishToNotion({
    required SharedContent content,
    required String processedContent,
    required IntegrationConfig notionConfig,
  }) async {
    print('$_tag: 开始发布到 Notion');
    
    if (!notionConfig.isValid) {
      throw NotionException('Notion 配置无效：请检查 API Key 和 Base URL');
    }
    
    if (notionConfig.databaseId == null || notionConfig.databaseId!.isEmpty) {
      throw NotionException('Notion Database ID 未配置：请在设置中配置数据库 ID');
    }
    
    // 获取数据库信息以了解可用属性
    final databaseInfo = await getDatabaseInfo(notionConfig);
    if (databaseInfo == null) {
      throw NotionException('无法获取数据库信息：请检查数据库 ID 和权限');
    }
    
    final url = Uri.parse('${notionConfig.baseUrl}/pages');
    final pageData = _buildPageDataWithProperties(
      content, 
      processedContent, 
      notionConfig.databaseId!, 
      databaseInfo
    );
    
    // 使用重试机制
    for (int attempt = 1; attempt <= _maxRetries; attempt++) {
      try {
        print('$_tag: 尝试发布 (第 $attempt 次)');
        
        final response = await _makeHttpRequest(
          url: url,
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer ${notionConfig.apiKey}',
            'Notion-Version': '2022-06-28',
          },
          body: jsonEncode(pageData),
        );
        
        if (response.statusCode == 200) {
          final responseData = jsonDecode(response.body) as Map<String, dynamic>;
          final pageId = responseData['id'] as String;
          final pageUrl = responseData['url'] as String;
          
          print('$_tag: 发布成功，页面ID: $pageId');
          
          return PublishRecord(
            integrationName: 'Notion',
            publishedAt: DateTime.now(),
            pageId: pageId,
            pageUrl: pageUrl,
          );
        } else {
          final errorMessage = _parseNotionError(response);
          throw NotionException('Notion API 调用失败: $errorMessage');
        }
      } catch (e) {
        print('$_tag: 第 $attempt 次尝试失败: $e');
        
        // 如果是最后一次尝试，抛出异常
        if (attempt == _maxRetries) {
          throw _handleNotionError(e);
        }
        
        // 如果不是网络错误，直接抛出
        if (!_isRetryableError(e)) {
          throw _handleNotionError(e);
        }
        
        // 等待后重试
        print('$_tag: 等待 ${_retryDelay.inSeconds} 秒后重试...');
        await Future.delayed(_retryDelay);
      }
    }
    
    throw NotionException('发布失败：已达到最大重试次数');
  }
  
  /// 构建 Notion 页面数据（带属性验证）
  static Map<String, dynamic> _buildPageDataWithProperties(
    SharedContent content,
    String processedContent,
    String databaseId,
    Map<String, dynamic> databaseInfo,
  ) {
    // 构建标题
    final title = _generateTitle(content);
    
    // 构建内容块
    final blocks = _buildContentBlocks(content, processedContent);
    
    // 获取数据库属性
    final properties = databaseInfo['properties'] as Map<String, dynamic>? ?? {};
    
    // 构建页面属性
    final pageProperties = <String, dynamic>{};
    
    // 添加标题属性（必需）
    if (properties.containsKey('title')) {
      final titleProperty = properties['title'] as Map<String, dynamic>;
      final titleType = titleProperty['type'] as String?;
      
      if (titleType == 'title') {
        pageProperties['title'] = {
          'title': [
            {
              'text': {
                'content': title,
              }
            }
          ]
        };
      } else if (titleType == 'rich_text') {
        // 如果 title 属性是 rich_text 类型
        pageProperties['title'] = {
          'rich_text': [
            {
              'text': {
                'content': title,
              }
            }
          ]
        };
      }
    } else if (properties.containsKey('Name')) {
      // 有些数据库使用 'Name' 作为标题
      final nameProperty = properties['Name'] as Map<String, dynamic>;
      final nameType = nameProperty['type'] as String?;
      
      if (nameType == 'title') {
        pageProperties['Name'] = {
          'title': [
            {
              'text': {
                'content': title,
              }
            }
          ]
        };
      } else if (nameType == 'rich_text') {
        pageProperties['Name'] = {
          'rich_text': [
            {
              'text': {
                'content': title,
              }
            }
          ]
        };
      }
    }
    
    // 尝试添加其他属性（如果存在）
    _addPropertyIfExists(pageProperties, properties, '来源应用', 'rich_text', content.sourceApp);
    _addPropertyIfExists(pageProperties, properties, 'Source App', 'rich_text', content.sourceApp);
    _addPropertyIfExists(pageProperties, properties, '接收时间', 'date', content.receivedAt.toIso8601String());
    _addPropertyIfExists(pageProperties, properties, 'Received At', 'date', content.receivedAt.toIso8601String());
    _addPropertyIfExists(pageProperties, properties, '状态', 'select', '已处理');
    _addPropertyIfExists(pageProperties, properties, 'Status', 'select', 'Processed');
    
    return {
      'parent': {
        'database_id': databaseId,
      },
      'properties': pageProperties,
      'children': blocks,
    };
  }
  
  /// 如果属性存在则添加
  static void _addPropertyIfExists(
    Map<String, dynamic> pageProperties,
    Map<String, dynamic> databaseProperties,
    String propertyName,
    String expectedType,
    dynamic value,
  ) {
    if (databaseProperties.containsKey(propertyName)) {
      final property = databaseProperties[propertyName] as Map<String, dynamic>;
      final actualType = property['type'] as String?;
      
      // 如果实际类型与期望类型匹配，或者可以兼容
      if (actualType == expectedType || _isCompatibleType(actualType, expectedType)) {
        switch (actualType) {
          case 'rich_text':
            pageProperties[propertyName] = {
              'rich_text': [
                {
                  'text': {
                    'content': value.toString(),
                  }
                }
              ]
            };
            break;
          case 'title':
            pageProperties[propertyName] = {
              'title': [
                {
                  'text': {
                    'content': value.toString(),
                  }
                }
              ]
            };
            break;
          case 'date':
            pageProperties[propertyName] = {
              'date': {
                'start': value.toString(),
              }
            };
            break;
          case 'select':
            pageProperties[propertyName] = {
              'select': {
                'name': value.toString(),
              }
            };
            break;
          case 'number':
            pageProperties[propertyName] = {
              'number': int.tryParse(value.toString()) ?? 0,
            };
            break;
          case 'checkbox':
            pageProperties[propertyName] = {
              'checkbox': value.toString().toLowerCase() == 'true',
            };
            break;
          case 'url':
            pageProperties[propertyName] = {
              'url': value.toString(),
            };
            break;
          case 'email':
            pageProperties[propertyName] = {
              'email': value.toString(),
            };
            break;
          case 'phone_number':
            pageProperties[propertyName] = {
              'phone_number': value.toString(),
            };
            break;
        }
      }
    }
  }
  
  /// 检查属性类型是否兼容
  static bool _isCompatibleType(String? actualType, String expectedType) {
    if (actualType == null) return false;
    
    // rich_text 和 title 可以互相兼容
    if ((actualType == 'rich_text' && expectedType == 'title') ||
        (actualType == 'title' && expectedType == 'rich_text')) {
      return true;
    }
    
    return false;
  }
  
  
  /// 生成页面标题
  static String _generateTitle(SharedContent content) {
    final text = content.text ?? '';
    if (text.isNotEmpty) {
      // 取前50个字符作为标题
      final title = text.length > 50 ? '${text.substring(0, 50)}...' : text;
      return title.replaceAll('\n', ' ').trim();
    }
    
    if (content.images.isNotEmpty) {
      return '图片分享 (${content.images.length}张)';
    }
    
    return '分享内容 - ${content.sourceApp}';
  }
  
  /// 构建内容块
  static List<Map<String, dynamic>> _buildContentBlocks(
    SharedContent content,
    String processedContent,
  ) {
    final blocks = <Map<String, dynamic>>[];
    
    // 添加原始内容标题
    blocks.add({
      'object': 'block',
      'type': 'heading_2',
      'heading_2': {
        'rich_text': [
          {
            'type': 'text',
            'text': {
              'content': '原始内容',
            }
          }
        ]
      }
    });
    
    // 添加原始文本内容
    if (content.text != null && content.text!.isNotEmpty) {
      blocks.add({
        'object': 'block',
        'type': 'paragraph',
        'paragraph': {
          'rich_text': [
            {
              'type': 'text',
              'text': {
                'content': content.text!,
              }
            }
          ]
        }
      });
    }
    
    // 添加图片信息
    if (content.images.isNotEmpty) {
      blocks.add({
        'object': 'block',
        'type': 'paragraph',
        'paragraph': {
          'rich_text': [
            {
              'type': 'text',
              'text': {
                'content': '包含 ${content.images.length} 张图片',
              }
            }
          ]
        }
      });
    }
    
    // 添加分隔线
    blocks.add({
      'object': 'block',
      'type': 'divider',
      'divider': {}
    });
    
    // 添加AI处理后的内容标题
    blocks.add({
      'object': 'block',
      'type': 'heading_2',
      'heading_2': {
        'rich_text': [
          {
            'type': 'text',
            'text': {
              'content': 'AI 处理结果',
            }
          }
        ]
      }
    });
    
    // 添加AI处理后的内容
    blocks.add({
      'object': 'block',
      'type': 'paragraph',
      'paragraph': {
        'rich_text': [
          {
            'type': 'text',
            'text': {
              'content': processedContent,
            }
          }
        ]
      }
    });
    
    // 添加元数据
    blocks.add({
      'object': 'block',
      'type': 'divider',
      'divider': {}
    });
    
    blocks.add({
      'object': 'block',
      'type': 'paragraph',
      'paragraph': {
        'rich_text': [
          {
            'type': 'text',
            'text': {
              'content': '处理时间: ${DateTime.now().toLocal().toString()}',
            }
          }
        ]
      }
    });
    
    return blocks;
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
  
  /// 处理 Notion 错误
  static NotionException _handleNotionError(dynamic error) {
    if (error is SocketException) {
      return NotionException(
        '网络连接失败：请检查网络连接或稍后重试\n'
        '错误详情：${error.message}',
      );
    }
    if (error is HttpException) {
      return NotionException(
        'HTTP 请求失败：${error.message}',
      );
    }
    if (error is http.ClientException) {
      return NotionException(
        '客户端请求失败：${error.message}',
      );
    }
    if (error is TimeoutException) {
      return NotionException(
        '请求超时：请检查网络连接或稍后重试',
      );
    }
    if (error is NotionException) {
      return error;
    }
    return NotionException('未知错误：${error.toString()}');
  }
  
  /// 解析 Notion API 错误响应
  static String _parseNotionError(http.Response response) {
    try {
      final errorData = jsonDecode(response.body) as Map<String, dynamic>;
      final message = errorData['message'] as String?;
      final code = errorData['code'] as String?;
      
      if (message != null) {
        return code != null ? '$code: $message' : message;
      }
    } catch (e) {
      // 解析失败，使用原始响应
    }
    
    return 'HTTP ${response.statusCode}: ${response.body}';
  }
  
  /// 测试 Notion 连接
  static Future<bool> testConnection(IntegrationConfig notionConfig) async {
    if (!notionConfig.isValid) {
      return false;
    }
    
    final url = Uri.parse('${notionConfig.baseUrl}/users/me');
    
    // 使用重试机制测试连接
    for (int attempt = 1; attempt <= _maxRetries; attempt++) {
      try {
        print('$_tag: 测试连接 (第 $attempt 次)');
        
        final client = http.Client();
        try {
          final response = await client
              .get(
                url,
                headers: {
                  'Authorization': 'Bearer ${notionConfig.apiKey}',
                  'Notion-Version': '2022-06-28',
                },
              )
              .timeout(_requestTimeout);
          
          if (response.statusCode == 200) {
            print('$_tag: 连接测试成功');
            return true;
          } else {
            print('$_tag: 连接测试失败: HTTP ${response.statusCode}');
            return false;
          }
        } finally {
          client.close();
        }
      } catch (e) {
        print('$_tag: 第 $attempt 次连接测试失败: $e');
        
        // 如果是最后一次尝试，返回失败
        if (attempt == _maxRetries) {
          return false;
        }
        
        // 如果不是网络错误，直接返回失败
        if (!_isRetryableError(e)) {
          return false;
        }
        
        // 等待后重试
        await Future.delayed(_retryDelay);
      }
    }
    
    return false;
  }
  
  /// 获取数据库信息
  static Future<Map<String, dynamic>?> getDatabaseInfo(
    IntegrationConfig notionConfig,
  ) async {
    try {
      if (!notionConfig.isValid || notionConfig.databaseId == null) {
        return null;
      }
      
      final url = Uri.parse('${notionConfig.baseUrl}/databases/${notionConfig.databaseId}');
      
      final client = http.Client();
      try {
        final response = await client
            .get(
              url,
              headers: {
                'Authorization': 'Bearer ${notionConfig.apiKey}',
                'Notion-Version': '2022-06-28',
              },
            )
            .timeout(_requestTimeout);
        
        if (response.statusCode == 200) {
          return jsonDecode(response.body) as Map<String, dynamic>;
        }
        
        return null;
      } finally {
        client.close();
      }
    } catch (e) {
      print('$_tag: 获取数据库信息失败: $e');
      return null;
    }
  }
  
  /// 获取数据库属性列表
  static Future<List<String>> getDatabaseProperties(
    IntegrationConfig notionConfig,
  ) async {
    try {
      final databaseInfo = await getDatabaseInfo(notionConfig);
      if (databaseInfo == null) {
        return [];
      }
      
      final properties = databaseInfo['properties'] as Map<String, dynamic>? ?? {};
      return properties.keys.toList();
    } catch (e) {
      print('$_tag: 获取数据库属性失败: $e');
      return [];
    }
  }
  
  /// 验证数据库属性
  static Future<Map<String, String>> validateDatabaseProperties(
    IntegrationConfig notionConfig,
  ) async {
    try {
      final databaseInfo = await getDatabaseInfo(notionConfig);
      if (databaseInfo == null) {
        return {'error': '无法获取数据库信息'};
      }
      
      final properties = databaseInfo['properties'] as Map<String, dynamic>? ?? {};
      final result = <String, String>{};
      
      // 检查必需的属性
      bool hasTitleProperty = false;
      String titlePropertyInfo = '';
      
      if (properties.containsKey('title')) {
        hasTitleProperty = true;
        final titleType = (properties['title'] as Map<String, dynamic>)['type'] as String?;
        titlePropertyInfo = 'title ($titleType)';
      } else if (properties.containsKey('Name')) {
        hasTitleProperty = true;
        final nameType = (properties['Name'] as Map<String, dynamic>)['type'] as String?;
        titlePropertyInfo = 'Name ($nameType)';
      }
      
      if (!hasTitleProperty) {
        result['warning'] = '数据库缺少标题属性 (title 或 Name)';
      } else {
        result['title_property'] = '找到标题属性: $titlePropertyInfo';
      }
      
      // 列出所有可用属性及其类型
      final propertyDetails = <String>[];
      properties.forEach((name, property) {
        final type = (property as Map<String, dynamic>)['type'] as String?;
        propertyDetails.add('$name ($type)');
      });
      
      result['available_properties'] = propertyDetails.join(', ');
      
      // 检查推荐的属性
      final recommendedProperties = ['来源应用', 'Source App', '接收时间', 'Received At', '状态', 'Status'];
      final missingRecommended = <String>[];
      
      for (final prop in recommendedProperties) {
        if (!properties.containsKey(prop)) {
          missingRecommended.add(prop);
        }
      }
      
      if (missingRecommended.isNotEmpty) {
        result['recommendation'] = '建议添加属性: ${missingRecommended.join(', ')}';
      }
      
      return result;
    } catch (e) {
      return {'error': '验证失败: $e'};
    }
  }
}
