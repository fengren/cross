import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart' as path;
import '../models/shared_content.dart';

/// 本地存储服务抽象类
abstract class LocalStorageService {
  Future<void> initialize();
  Future<String> saveSharedContent(SharedContent content);
  Future<List<ShareHistory>> getShareHistory();
  Future<ShareHistory?> getShareHistoryById(String id);
  Future<void> deleteShareHistory(String id);
  Future<String> saveImageToLocal(String sourceUri, String localDirectory, String fileName);
  Future<void> createDirectory(String path);
}

/// 本地存储服务实现类
class LocalStorageServiceImpl implements LocalStorageService {
  static const String _tag = '[LocalStorageService]';
  static const String _dbName = 'share_history.db';
  static const String _tableName = 'share_history';
  
  Database? _database;
  String? _appDocumentsPath;
  
  @override
  Future<void> initialize() async {
    try {
      // 获取应用文档目录
      final directory = await getApplicationDocumentsDirectory();
      _appDocumentsPath = directory.path;
      
      // 初始化数据库
      await _initDatabase();
      
      print('$_tag: Service initialized successfully');
    } catch (e) {
      print('$_tag: Failed to initialize service: $e');
      rethrow;
    }
  }
  
  /// 初始化数据库
  Future<void> _initDatabase() async {
    final dbPath = path.join(_appDocumentsPath!, _dbName);
    
    _database = await openDatabase(
      dbPath,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE $_tableName (
            id TEXT PRIMARY KEY,
            title TEXT NOT NULL,
            created_at INTEGER NOT NULL,
            directory_path TEXT NOT NULL,
            message_count INTEGER NOT NULL DEFAULT 0,
            image_count INTEGER NOT NULL DEFAULT 0
          )
        ''');
      },
    );
  }
  
  @override
  Future<String> saveSharedContent(SharedContent content) async {
    try {
      // 创建本地目录
      final localDirectory = path.join(_appDocumentsPath!, 'shared_content', content.localDirectory);
      await createDirectory(localDirectory);
      
      // 保存图片到本地
      final updatedImages = <SharedImage>[];
      if (content.images.isNotEmpty) {
        final imagesDir = path.join(localDirectory, 'images');
        await createDirectory(imagesDir);
        
        for (final image in content.images) {
          final localPath = await saveImageToLocal(
            image.uri,
            imagesDir,
            image.fileName ?? 'image.jpg',
          );
          
          updatedImages.add(SharedImage(
            uri: image.uri,
            localPath: localPath,
            fileName: image.fileName,
            fileSize: image.fileSize,
          ));
        }
      }
      
      // 生成标题
      final title = _generateTitle(content);
      
      // 保存到数据库
      final shareHistory = ShareHistory(
        id: content.id,
        title: title,
        createdAt: content.receivedAt,
        directoryPath: localDirectory,
        messageCount: content.text != null ? 1 : 0,
        imageCount: updatedImages.length,
      );
      
      await _insertShareHistory(shareHistory);
      
      print('$_tag: Saved shared content to $localDirectory');
      return localDirectory;
    } catch (e) {
      print('$_tag: Failed to save shared content: $e');
      rethrow;
    }
  }
  
  @override
  Future<List<ShareHistory>> getShareHistory() async {
    try {
      final List<Map<String, dynamic>> maps = await _database!.query(
        _tableName,
        orderBy: 'created_at DESC',
      );
      
      return maps.map((map) => ShareHistory.fromJson(map)).toList();
    } catch (e) {
      print('$_tag: Failed to get share history: $e');
      return [];
    }
  }
  
  @override
  Future<ShareHistory?> getShareHistoryById(String id) async {
    try {
      final List<Map<String, dynamic>> maps = await _database!.query(
        _tableName,
        where: 'id = ?',
        whereArgs: [id],
        limit: 1,
      );
      
      if (maps.isNotEmpty) {
        return ShareHistory.fromJson(maps.first);
      }
      return null;
    } catch (e) {
      print('$_tag: Failed to get share history by id: $e');
      return null;
    }
  }
  
  @override
  Future<void> deleteShareHistory(String id) async {
    try {
      // 获取历史记录
      final history = await getShareHistoryById(id);
      if (history == null) return;
      
      // 删除本地文件夹
      final directory = Directory(history.directoryPath);
      if (await directory.exists()) {
        await directory.delete(recursive: true);
      }
      
      // 从数据库删除记录
      await _database!.delete(
        _tableName,
        where: 'id = ?',
        whereArgs: [id],
      );
      
      print('$_tag: Deleted share history: $id');
    } catch (e) {
      print('$_tag: Failed to delete share history: $e');
      rethrow;
    }
  }
  
  @override
  Future<String> saveImageToLocal(String sourceUri, String localDirectory, String fileName) async {
    try {
      final sourceFile = File(sourceUri);
      if (!await sourceFile.exists()) {
        throw Exception('Source file does not exist: $sourceUri');
      }
      
      final localPath = path.join(localDirectory, fileName);
      
      // 复制文件到本地目录
      await sourceFile.copy(localPath);
      
      print('$_tag: Saved image to $localPath');
      return localPath;
    } catch (e) {
      print('$_tag: Failed to save image: $e');
      rethrow;
    }
  }
  
  @override
  Future<void> createDirectory(String path) async {
    try {
      final directory = Directory(path);
      if (!await directory.exists()) {
        await directory.create(recursive: true);
      }
    } catch (e) {
      print('$_tag: Failed to create directory: $e');
      rethrow;
    }
  }
  
  /// 插入分享历史记录
  Future<void> _insertShareHistory(ShareHistory history) async {
    await _database!.insert(
      _tableName,
      history.toJson(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
  
  /// 生成标题
  String _generateTitle(SharedContent content) {
    if (content.text != null && content.text!.isNotEmpty) {
      // 如果有文本，使用文本的前30个字符作为标题
      final text = content.text!.trim();
      if (text.length <= 30) {
        return text;
      }
      return '${text.substring(0, 30)}...';
    }
    
    if (content.images.isNotEmpty) {
      // 如果只有图片，根据图片数量生成标题
      final count = content.images.length;
      return count == 1 ? '分享的图片' : '分享的 $count 张图片';
    }
    
    // 默认标题
    return '分享内容';
  }
  
  /// 释放资源
  Future<void> dispose() async {
    await _database?.close();
    _database = null;
    print('$_tag: Service disposed');
  }
}

/// SharedImage 扩展方法
extension SharedImageExtension on SharedImage {
  SharedImage copyWith({
    String? uri,
    String? localPath,
    String? fileName,
    int? fileSize,
  }) {
    return SharedImage(
      uri: uri ?? this.uri,
      localPath: localPath ?? this.localPath,
      fileName: fileName ?? this.fileName,
      fileSize: fileSize ?? this.fileSize,
    );
  }
}