/// 分享的图片数据
class SharedImage {
  final String uri;
  final String localPath;
  final String? fileName;
  final int? fileSize;
  
  const SharedImage({
    required this.uri,
    required this.localPath,
    this.fileName,
    this.fileSize,
  });
  
  Map<String, dynamic> toJson() {
    return {
      'uri': uri,
      'localPath': localPath,
      'fileName': fileName,
      'fileSize': fileSize,
    };
  }
  
  factory SharedImage.fromJson(Map<String, dynamic> json) {
    return SharedImage(
      uri: json['uri'] as String,
      localPath: json['localPath'] as String,
      fileName: json['fileName'] as String?,
      fileSize: json['fileSize'] as int?,
    );
  }
}

/// 发布状态枚举
enum PublishStatus {
  notPublished,
  publishing,
  published,
  failed,
}

/// 发布记录
class PublishRecord {
  final String integrationName;
  final DateTime publishedAt;
  final String? pageId;
  final String? pageUrl;
  
  const PublishRecord({
    required this.integrationName,
    required this.publishedAt,
    this.pageId,
    this.pageUrl,
  });
  
  Map<String, dynamic> toJson() {
    return {
      'integrationName': integrationName,
      'publishedAt': publishedAt.toIso8601String(),
      'pageId': pageId,
      'pageUrl': pageUrl,
    };
  }
  
  factory PublishRecord.fromJson(Map<String, dynamic> json) {
    return PublishRecord(
      integrationName: json['integrationName'] as String,
      publishedAt: DateTime.parse(json['publishedAt'] as String),
      pageId: json['pageId'] as String?,
      pageUrl: json['pageUrl'] as String?,
    );
  }
}

/// 分享的内容数据
class SharedContent {
  final String id;
  final String? text;
  final List<SharedImage> images;
  final DateTime receivedAt;
  final String sourceApp;
  final String localDirectory;
  
  // AI 处理相关字段
  final String? aiProcessedContent;
  final PublishStatus publishStatus;
  final List<PublishRecord> publishedTo;
  final DateTime? lastProcessedAt;
  
  const SharedContent({
    required this.id,
    this.text,
    required this.images,
    required this.receivedAt,
    required this.sourceApp,
    required this.localDirectory,
    this.aiProcessedContent,
    this.publishStatus = PublishStatus.notPublished,
    this.publishedTo = const [],
    this.lastProcessedAt,
  });
  
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'text': text,
      'images': images.map((img) => img.toJson()).toList(),
      'receivedAt': receivedAt.toIso8601String(),
      'sourceApp': sourceApp,
      'localDirectory': localDirectory,
      'aiProcessedContent': aiProcessedContent,
      'publishStatus': publishStatus.name,
      'publishedTo': publishedTo.map((record) => record.toJson()).toList(),
      'lastProcessedAt': lastProcessedAt?.toIso8601String(),
    };
  }
  
  factory SharedContent.fromJson(Map<String, dynamic> json) {
    return SharedContent(
      id: json['id'] as String,
      text: json['text'] as String?,
      images: (json['images'] as List<dynamic>)
          .map((img) => SharedImage.fromJson(img as Map<String, dynamic>))
          .toList(),
      receivedAt: DateTime.parse(json['receivedAt'] as String),
      sourceApp: json['sourceApp'] as String,
      localDirectory: json['localDirectory'] as String,
      aiProcessedContent: json['aiProcessedContent'] as String?,
      publishStatus: PublishStatus.values.firstWhere(
        (status) => status.name == json['publishStatus'],
        orElse: () => PublishStatus.notPublished,
      ),
      publishedTo: (json['publishedTo'] as List<dynamic>?)
          ?.map((record) => PublishRecord.fromJson(record as Map<String, dynamic>))
          .toList() ?? [],
      lastProcessedAt: json['lastProcessedAt'] != null 
          ? DateTime.parse(json['lastProcessedAt'] as String)
          : null,
    );
  }
  
  /// 复制并修改内容
  SharedContent copyWith({
    String? id,
    String? text,
    List<SharedImage>? images,
    DateTime? receivedAt,
    String? sourceApp,
    String? localDirectory,
    String? aiProcessedContent,
    PublishStatus? publishStatus,
    List<PublishRecord>? publishedTo,
    DateTime? lastProcessedAt,
  }) {
    return SharedContent(
      id: id ?? this.id,
      text: text ?? this.text,
      images: images ?? this.images,
      receivedAt: receivedAt ?? this.receivedAt,
      sourceApp: sourceApp ?? this.sourceApp,
      localDirectory: localDirectory ?? this.localDirectory,
      aiProcessedContent: aiProcessedContent ?? this.aiProcessedContent,
      publishStatus: publishStatus ?? this.publishStatus,
      publishedTo: publishedTo ?? this.publishedTo,
      lastProcessedAt: lastProcessedAt ?? this.lastProcessedAt,
    );
  }
}