import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/shared_content.dart';

/// 分享历史记录模型
class ShareHistory {
  final String id;
  final String title;
  final DateTime createdAt;
  final String directoryPath;
  final int messageCount;
  final int imageCount;
  
  const ShareHistory({
    required this.id,
    required this.title,
    required this.createdAt,
    required this.directoryPath,
    required this.messageCount,
    required this.imageCount,
  });
  
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'createdAt': createdAt.toIso8601String(),
      'directoryPath': directoryPath,
      'messageCount': messageCount,
      'imageCount': imageCount,
    };
  }
  
  factory ShareHistory.fromJson(Map<String, dynamic> json) {
    return ShareHistory(
      id: json['id'] as String,
      title: json['title'] as String,
      createdAt: DateTime.parse(json['createdAt'] as String),
      directoryPath: json['directoryPath'] as String,
      messageCount: json['messageCount'] as int,
      imageCount: json['imageCount'] as int,
    );
  }
}

/// 本地存储服务
class LocalStorageService {
  static Database? _database;
  static SharedPreferences? _prefs;
  
  /// 获取数据库实例
  Future<Database> get database async {
    if (kIsWeb) {
      throw UnsupportedError('Web平台不支持SQLite数据库');
    }
    _database ??= await _initDatabase();
    return _database!;
  }
  
  /// 获取SharedPreferences实例
  Future<SharedPreferences> get preferences async {
    _prefs ??= await SharedPreferences.getInstance();
    return _prefs!;
  }
  
  /// 初始化数据库
  Future<Database> _initDatabase() async {
    if (kIsWeb) {
      throw UnsupportedError('Web平台不支持SQLite数据库');
    }
    
    final appDir = await getApplicationDocumentsDirectory();
    final dbPath = path.join(appDir.path, 'shared_content', 'index.db');
    
    // 确保目录存在
    await Directory(path.dirname(dbPath)).create(recursive: true);
    
    return await openDatabase(
      dbPath,
      version: 1,
      onCreate: _createTables,
    );
  }
  
  /// 创建数据库表
  Future<void> _createTables(Database db, int version) async {
    await db.execute('''
      CREATE TABLE share_history (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        created_at TEXT NOT NULL,
        directory_path TEXT NOT NULL,
        message_count INTEGER NOT NULL,
        image_count INTEGER NOT NULL
      )
    ''');
  }
  
  /// 保存分享内容
  Future<void> saveSharedContent(SharedContent content) async {
    try {
      if (kIsWeb) {
        await _saveContentToWeb(content);
      } else {
        // 保存内容到JSON文件
        await _saveContentToFile(content);
        
        // 保存历史记录到数据库
        await _saveHistoryRecord(content);
      }
    } catch (e) {
      print('保存分享内容失败: $e');
      rethrow;
    }
  }
  
  /// 更新 AI 处理内容
  Future<void> updateAIProcessedContent(String contentId, String aiContent) async {
    try {
      // 获取现有内容
      SharedContent? existingContent = await getSharedContentById(contentId);
      
      if (existingContent == null) {
        print('警告：找不到内容记录 $contentId，尝试通过其他方式查找...');
        
        // 尝试通过目录路径查找
        existingContent = await _findContentByDirectory(contentId);
        
        if (existingContent == null) {
          // 如果还是找不到，尝试创建临时内容记录
          print('无法找到内容记录 $contentId，创建临时记录用于保存 AI 内容');
          existingContent = await _createTemporaryContentRecord(contentId);
        }
      }
      
      if (existingContent != null) {
        // 更新 AI 处理内容
        await _updateContentAIProcessed(existingContent, aiContent);
      } else {
        print('无法创建或找到内容记录，跳过 AI 内容更新');
      }
      
    } catch (e) {
      print('更新 AI 处理内容失败: $e');
      // 不重新抛出异常，避免影响用户体验
    }
  }
  
  /// 创建临时内容记录
  Future<SharedContent?> _createTemporaryContentRecord(String contentId) async {
    try {
      // 创建一个基本的内容记录，只包含必要信息
      final tempContent = SharedContent(
        id: contentId,
        text: '临时记录',
        images: [],
        receivedAt: DateTime.now(),
        sourceApp: 'Unknown',
        localDirectory: contentId,
      );
      
      // 保存临时记录
      await saveSharedContent(tempContent);
      print('已创建临时内容记录: $contentId');
      
      return tempContent;
    } catch (e) {
      print('创建临时内容记录失败: $e');
      return null;
    }
  }
  
  /// 更新内容的 AI 处理信息
  Future<void> _updateContentAIProcessed(SharedContent content, String aiContent) async {
    final updatedContent = content.copyWith(
      aiProcessedContent: aiContent,
      lastProcessedAt: DateTime.now(),
    );
    
    // 保存更新后的内容
    await saveSharedContent(updatedContent);
    print('AI 处理内容已更新: ${content.id}');
  }
  
  /// 通过目录路径查找内容
  Future<SharedContent?> _findContentByDirectory(String contentId) async {
    try {
      // 尝试通过可能的目录路径查找
      final possiblePaths = [
        contentId, // 直接使用 ID 作为路径
        'shared_content/$contentId', // 标准路径格式
      ];
      
      for (final path in possiblePaths) {
        final content = await loadSharedContent(path);
        if (content != null) {
          return content;
        }
      }
      
      return null;
    } catch (e) {
      print('通过目录路径查找内容失败: $e');
      return null;
    }
  }
  
  /// 根据 ID 获取分享内容
  Future<SharedContent?> getSharedContentById(String contentId) async {
    try {
      if (kIsWeb) {
        return await _getContentFromWebById(contentId);
      } else {
        return await _getContentFromFileById(contentId);
      }
    } catch (e) {
      print('获取分享内容失败: $e');
      return null;
    }
  }
  
  /// 保存内容到文件
  Future<void> _saveContentToFile(SharedContent content) async {
    // 获取应用文档目录
    final appDir = await getApplicationDocumentsDirectory();
    
    // 构建完整的目录路径
    String contentDirPath;
    if (path.isAbsolute(content.localDirectory)) {
      // 如果已经是绝对路径，直接使用
      contentDirPath = content.localDirectory;
    } else {
      // 如果是相对路径，拼接应用目录
      contentDirPath = path.join(appDir.path, 'shared_content', content.localDirectory);
    }
    
    final contentDir = Directory(contentDirPath);
    
    // 确保目录存在
    if (!await contentDir.exists()) {
      await contentDir.create(recursive: true);
    }
    
    final contentFile = File(path.join(contentDir.path, 'content.json'));
    await contentFile.writeAsString(jsonEncode(content.toJson()));
  }
  
  /// 保存历史记录
  Future<void> _saveHistoryRecord(SharedContent content) async {
    final db = await database;
    
    final title = _generateTitle(content);
    final history = ShareHistory(
      id: content.id,
      title: title,
      createdAt: content.receivedAt,
      directoryPath: content.localDirectory,
      messageCount: content.text != null ? 1 : 0,
      imageCount: content.images.length,
    );
    
    await db.insert(
      'share_history',
      {
        'id': history.id,
        'title': history.title,
        'created_at': history.createdAt.toIso8601String(),
        'directory_path': history.directoryPath,
        'message_count': history.messageCount,
        'image_count': history.imageCount,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
  
  /// 生成历史记录标题
  String _generateTitle(SharedContent content) {
    if (content.text != null && content.text!.isNotEmpty) {
      // 使用文本内容的前30个字符作为标题
      final text = content.text!.trim();
      if (text.length <= 30) {
        return text;
      }
      return '${text.substring(0, 30)}...';
    }
    
    if (content.images.isNotEmpty) {
      return '${content.images.length}张图片';
    }
    
    return '分享内容 - ${content.receivedAt.toString().substring(0, 16)}';
  }
  
  /// 获取分享历史记录
  Future<List<ShareHistory>> getShareHistory() async {
    try {
      if (kIsWeb) {
        return await _getShareHistoryFromWeb();
      } else {
        final db = await database;
        final maps = await db.query(
          'share_history',
          orderBy: 'created_at DESC',
        );
        
        return maps.map((map) => ShareHistory(
          id: map['id'] as String,
          title: map['title'] as String,
          createdAt: DateTime.parse(map['created_at'] as String),
          directoryPath: map['directory_path'] as String,
          messageCount: map['message_count'] as int,
          imageCount: map['image_count'] as int,
        )).toList();
      }
    } catch (e) {
      print('获取分享历史失败: $e');
      return [];
    }
  }
  
  /// 加载分享内容
  Future<SharedContent?> loadSharedContent(String directoryPath) async {
    try {
      if (kIsWeb) {
        return await _loadContentFromWeb(directoryPath);
      } else {
        // 获取应用文档目录
        final appDir = await getApplicationDocumentsDirectory();
        
        // 构建完整的目录路径
        String contentDirPath;
        if (path.isAbsolute(directoryPath)) {
          // 如果已经是绝对路径，直接使用
          contentDirPath = directoryPath;
        } else {
          // 如果是相对路径，拼接应用目录
          contentDirPath = path.join(appDir.path, 'shared_content', directoryPath);
        }
        
        final contentDir = Directory(contentDirPath);
        final contentFile = File(path.join(contentDir.path, 'content.json'));
        
        if (!await contentFile.exists()) {
          return null;
        }
        
        final jsonString = await contentFile.readAsString();
        final jsonData = jsonDecode(jsonString) as Map<String, dynamic>;
        
        return SharedContent.fromJson(jsonData);
      }
    } catch (e) {
      print('加载分享内容失败: $e');
      return null;
    }
  }
  
  /// 删除分享记录
  Future<void> deleteShareRecord(String id) async {
    try {
      final db = await database;
      
      // 获取记录信息
      final maps = await db.query(
        'share_history',
        where: 'id = ?',
        whereArgs: [id],
      );
      
      if (maps.isNotEmpty) {
        final directoryPath = maps.first['directory_path'] as String;
        
        // 构建完整的目录路径
        final appDir = await getApplicationDocumentsDirectory();
        String fullDirectoryPath;
        if (path.isAbsolute(directoryPath)) {
          fullDirectoryPath = directoryPath;
        } else {
          fullDirectoryPath = path.join(appDir.path, 'shared_content', directoryPath);
        }
        
        // 删除文件目录
        final directory = Directory(fullDirectoryPath);
        if (await directory.exists()) {
          await directory.delete(recursive: true);
        }
        
        // 删除数据库记录
        await db.delete(
          'share_history',
          where: 'id = ?',
          whereArgs: [id],
        );
      }
    } catch (e) {
      print('删除分享记录失败: $e');
      rethrow;
    }
  }
  
  /// 清理所有数据
  Future<void> clearAllData() async {
    try {
      final db = await database;
      
      // 删除所有记录
      await db.delete('share_history');
      
      // 删除所有文件
      final appDir = await getApplicationDocumentsDirectory();
      final shareDir = Directory(path.join(appDir.path, 'shared_content'));
      
      if (await shareDir.exists()) {
        await shareDir.delete(recursive: true);
      }
    } catch (e) {
      print('清理数据失败: $e');
      rethrow;
    }
  }
  
  /// Web平台保存内容
  Future<void> _saveContentToWeb(SharedContent content) async {
    final prefs = await preferences;
    final contentJson = jsonEncode(content.toJson());
    
    // 保存内容
    await prefs.setString('content_${content.id}', contentJson);
    
    // 更新历史记录列表
    final historyIds = prefs.getStringList('history_ids') ?? [];
    if (!historyIds.contains(content.id)) {
      historyIds.insert(0, content.id);
      await prefs.setStringList('history_ids', historyIds);
    }
    
    // 保存历史记录信息
    final title = _generateTitle(content);
    final historyData = {
      'id': content.id,
      'title': title,
      'createdAt': content.receivedAt.toIso8601String(),
      'directoryPath': content.localDirectory,
      'messageCount': content.text != null ? 1 : 0,
      'imageCount': content.images.length,
    };
    await prefs.setString('history_${content.id}', jsonEncode(historyData));
  }
  
  /// Web平台获取历史记录
  Future<List<ShareHistory>> _getShareHistoryFromWeb() async {
    final prefs = await preferences;
    final historyIds = prefs.getStringList('history_ids') ?? [];
    final histories = <ShareHistory>[];
    
    for (final id in historyIds) {
      final historyJson = prefs.getString('history_$id');
      if (historyJson != null) {
        try {
          final historyData = jsonDecode(historyJson) as Map<String, dynamic>;
          histories.add(ShareHistory(
            id: historyData['id'] as String,
            title: historyData['title'] as String,
            createdAt: DateTime.parse(historyData['createdAt'] as String),
            directoryPath: historyData['directoryPath'] as String,
            messageCount: historyData['messageCount'] as int,
            imageCount: historyData['imageCount'] as int,
          ));
        } catch (e) {
          print('解析历史记录失败: $e');
        }
      }
    }
    
    return histories;
  }
  
  /// Web平台加载内容
  Future<SharedContent?> _loadContentFromWeb(String directoryPath) async {
    final prefs = await preferences;
    
    // 从directoryPath中提取ID
    final id = directoryPath.split('/').last;
    final contentJson = prefs.getString('content_$id');
    
    if (contentJson != null) {
      try {
        final contentData = jsonDecode(contentJson) as Map<String, dynamic>;
        return SharedContent.fromJson(contentData);
      } catch (e) {
        print('解析内容失败: $e');
      }
    }
    
    return null;
  }
  
  /// Web平台根据ID获取内容
  Future<SharedContent?> _getContentFromWebById(String contentId) async {
    final prefs = await preferences;
    final contentJson = prefs.getString('content_$contentId');
    
    if (contentJson != null) {
      try {
        final contentData = jsonDecode(contentJson) as Map<String, dynamic>;
        return SharedContent.fromJson(contentData);
      } catch (e) {
        print('解析内容JSON失败: $e');
        return null;
      }
    }
    
    return null;
  }
  
  /// 文件平台根据ID获取内容
  Future<SharedContent?> _getContentFromFileById(String contentId) async {
    try {
      // 获取应用文档目录
      final appDir = await getApplicationDocumentsDirectory();
      final contentDir = Directory(path.join(appDir.path, 'shared_content', contentId));
      
      if (!contentDir.existsSync()) {
        return null;
      }
      
      final contentFile = File(path.join(contentDir.path, 'content.json'));
      if (!contentFile.existsSync()) {
        return null;
      }
      
      final contentJson = await contentFile.readAsString();
      final contentData = jsonDecode(contentJson) as Map<String, dynamic>;
      return SharedContent.fromJson(contentData);
    } catch (e) {
      print('从文件加载内容失败: $e');
      return null;
    }
  }
  
  /// 关闭数据库
  Future<void> close() async {
    if (_database != null) {
      await _database!.close();
      _database = null;
    }
  }
}