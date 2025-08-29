# 系统分享接收功能设计文档

## 需求分析

### 核心需求
- 接收来自其他应用（特别是微信）的分享内容
- 原封不动展示聊天记录，包含文字和图片
- 支持系统级分享机制

### 边界确认
1. **输入边界**：
   - 支持文本分享（聊天记录文字内容）
   - 支持图片分享（聊天记录中的图片）
   - 支持混合内容分享（文字+图片组合）

2. **输出边界**：
   - 在应用内完整展示分享内容
   - 保持原有格式和布局
   - 支持图片查看和缩放
   - 提供历史分享记录列表
   - 支持查看和管理历史记录

3. **存储边界**：
   - 每次分享创建独立目录（以时间命名）
   - 本地持久化存储分享内容
   - 支持历史记录的增删查改

4. **技术边界**：
   - Android平台优先（iOS需要额外配置）
   - 依赖系统Intent机制
   - 需要处理不同数据格式

## 数据结构设计

### 分享数据模型
```dart
class SharedContent {
  final String id; // 唯一标识符
  final String? text;
  final List<SharedImage> images;
  final DateTime receivedAt;
  final String sourceApp;
  final String localDirectory; // 本地存储目录路径
  
  const SharedContent({
    required this.id,
    this.text,
    required this.images,
    required this.receivedAt,
    required this.sourceApp,
    required this.localDirectory,
  });
}

class SharedImage {
  final String uri;
  final String localPath; // 本地存储路径
  final String? fileName;
  final int? fileSize;
  
  const SharedImage({
    required this.uri,
    required this.localPath,
    this.fileName,
    this.fileSize,
  });
}

// 历史记录模型
class ShareHistory {
  final String id;
  final String title; // 显示标题（基于内容生成）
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
}
```

### 聊天记录数据模型
```dart
class ChatMessage {
  final String id;
  final String content;
  final ChatMessageType type;
  final DateTime timestamp;
  final String? imageUrl;
  
  const ChatMessage({
    required this.id,
    required this.content,
    required this.type,
    required this.timestamp,
    this.imageUrl,
  });
}

enum ChatMessageType {
  text,
  image,
  mixed,
}
```

## 模块设计

### 1. 分享接收模块 (ShareReceiverService)
**职责**：
- 监听系统分享Intent
- 解析分享数据
- 数据格式转换
- 创建本地存储目录

**接口**：
```dart
abstract class ShareReceiverService {
  Stream<SharedContent> get sharedContentStream;
  Future<void> initialize();
  Future<SharedContent?> getInitialSharedContent();
  Future<String> createLocalDirectory(DateTime timestamp);
}
```

### 2. 本地存储模块 (LocalStorageService)
**职责**：
- 管理本地文件存储
- 创建时间命名的目录
- 保存分享内容和图片
- 维护历史记录索引

**接口**：
```dart
abstract class LocalStorageService {
  Future<String> createShareDirectory(DateTime timestamp);
  Future<void> saveSharedContent(SharedContent content);
  Future<List<ShareHistory>> getShareHistory();
  Future<SharedContent?> loadSharedContent(String directoryPath);
  Future<void> deleteShareRecord(String id);
}
```

### 3. 数据解析模块 (ContentParser)
**职责**：
- 解析文本内容
- 处理图片数据
- 格式化聊天记录
- 生成历史记录标题

**接口**：
```dart
abstract class ContentParser {
  List<ChatMessage> parseSharedContent(SharedContent content);
  Future<String> saveImageLocally(SharedImage image, String directory);
  String generateHistoryTitle(SharedContent content);
}
```

### 4. UI展示模块
#### ChatDisplayWidget
**职责**：
- 展示聊天记录
- 处理图片显示
- 支持交互操作

#### ShareHistoryListWidget
**职责**：
- 展示历史分享记录列表
- 支持搜索和筛选
- 提供删除和查看操作

## 接口契约

### Android Intent Filter配置
```xml
<intent-filter>
    <action android:name="android.intent.action.SEND" />
    <category android:name="android.intent.category.DEFAULT" />
    <data android:mimeType="text/plain" />
</intent-filter>
<intent-filter>
    <action android:name="android.intent.action.SEND" />
    <category android:name="android.intent.category.DEFAULT" />
    <data android:mimeType="image/*" />
</intent-filter>
<intent-filter>
    <action android:name="android.intent.action.SEND_MULTIPLE" />
    <category android:name="android.intent.category.DEFAULT" />
    <data android:mimeType="image/*" />
</intent-filter>
```

### 依赖包需求
- `receive_sharing_intent`: 处理系统分享
- `path_provider`: 本地文件存储
- `cached_network_image`: 图片缓存和显示
- `sqflite`: 本地数据库（存储历史记录索引）
- `intl`: 日期时间格式化

## 特殊情况处理

1. **空数据处理**：分享内容为空时显示提示信息
2. **大图片处理**：压缩和缓存机制
3. **网络图片处理**：离线缓存和加载状态
4. **权限处理**：存储权限申请
5. **错误处理**：解析失败和网络错误

## 复杂度分析

**时间复杂度**：
- 文本解析：O(n) - n为文本长度
- 图片处理：O(m) - m为图片数量
- UI渲染：O(k) - k为消息数量

**空间复杂度**：
- 内存占用：主要来自图片缓存
- 存储占用：本地图片文件

## 破坏性分析

**不会破坏**：
- 现有应用功能
- 系统分享机制
- 其他应用的分享功能

**潜在风险**：
- 大量图片可能占用存储空间
- 内存泄漏风险（图片未及时释放）

## 实用性验证

**解决的真实问题**：
- 用户需要在应用间快速分享聊天记录
- 保持内容完整性和格式
- 提供良好的查看体验

**生产环境可行性**：
- 依赖成熟的系统API
- 使用稳定的Flutter插件
- 标准的Android开发模式

## 目录结构设计

```
app_documents/
└── shared_content/
    ├── 20240120_143022/          # 时间命名的目录
    │   ├── content.json          # 分享内容元数据
    │   ├── messages.json         # 解析后的聊天记录
    │   └── images/               # 图片文件
    │       ├── image_001.jpg
    │       └── image_002.png
    ├── 20240120_150315/
    │   ├── content.json
    │   ├── messages.json
    │   └── images/
    └── index.db                  # SQLite数据库索引
```

## 实现优先级

1. **高优先级**：
   - 基础分享接收和文本显示
   - 本地目录创建和文件存储
   - 历史记录数据库设计

2. **中优先级**：
   - 图片处理和显示
   - 历史记录列表UI
   - 搜索和筛选功能

3. **低优先级**：
   - UI优化和交互增强
   - 批量删除和导出功能

---

**设计原则遵循**：
- ✅ 好品味：统一的数据结构，消除特殊情况
- ✅ 不破坏用户空间：完全向后兼容
- ✅ 实用主义：解决真实的分享需求
- ✅ 简洁性：模块职责单一，接口清晰