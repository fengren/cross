# 多卡片标记系统设计文档

## 需求分析

### 问题定义
当前应用需要支持两种不同类型的内容卡片：
1. **分享卡片**：来自其他应用分享的聊天记录
2. **录音卡片**：用户录制的音频内容

两种卡片需要在UI上有明确的视觉区分，并且具备不同的功能特性。

### 边界确认
- 分享卡片：已有完整实现，包含文本、图片、来源应用信息
- 录音卡片：新增功能，包含音频文件、波形数据、标记点
- 两种卡片共存于同一历史列表中
- 需要统一的数据模型和存储机制

## 数据结构设计

### 核心枚举类型
```dart
enum ContentType {
  share,    // 分享内容
  audio,    // 录音内容
}
```

### 统一历史记录模型
```dart
class UnifiedHistory {
  final String id;
  final String title;
  final DateTime createdAt;
  final String directoryPath;
  final ContentType type;  // 新增：内容类型
  
  // 分享内容特有字段
  final int? messageCount;
  final int? imageCount;
  final String? sourceApp;
  
  // 录音内容特有字段
  final Duration? audioDuration;
  final int? markCount;
  final String? audioFormat;
  
  const UnifiedHistory({
    required this.id,
    required this.title,
    required this.createdAt,
    required this.directoryPath,
    required this.type,
    this.messageCount,
    this.imageCount,
    this.sourceApp,
    this.audioDuration,
    this.markCount,
    this.audioFormat,
  });
}
```

### 录音内容数据模型
```dart
class AudioContent {
  final String id;
  final String title;
  final String audioFilePath;
  final String waveformDataPath;
  final Duration duration;
  final DateTime recordedAt;
  final List<AudioMark> marks;
  final String format; // 'wav', 'mp3', etc.
  
  const AudioContent({
    required this.id,
    required this.title,
    required this.audioFilePath,
    required this.waveformDataPath,
    required this.duration,
    required this.recordedAt,
    required this.marks,
    required this.format,
  });
}

class AudioMark {
  final String id;
  final Duration position;
  final String? label;
  final Color? color;
  
  const AudioMark({
    required this.id,
    required this.position,
    this.label,
    this.color,
  });
}
```

## UI设计规范

### 卡片视觉区分

#### 分享卡片
- **图标**：`Icons.forum` (混合), `Icons.photo_library` (图片), `Icons.article` (文本)
- **颜色**：蓝色系 (`Colors.blue`)
- **标识**：显示来源应用名称
- **信息**：消息数量、图片数量、时间

#### 录音卡片
- **图标**：`Icons.mic` (录音), `Icons.audiotrack` (音频)
- **颜色**：绿色系 (`Colors.green`)
- **标识**：显示录音时长
- **信息**：标记数量、音频格式、时间

### 卡片布局设计
```dart
Widget _buildUnifiedHistoryItem(BuildContext context, UnifiedHistory history) {
  return Container(
    margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: Theme.of(context).cardColor,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(
        color: _getTypeColor(history.type).withOpacity(0.3),
        width: 2,
      ),
    ),
    child: Row(
      children: [
        // 类型图标
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                _getTypeColor(history.type),
                _getTypeColor(history.type).withOpacity(0.8),
              ],
            ),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            _getTypeIcon(history.type),
            color: Colors.white,
            size: 24,
          ),
        ),
        const SizedBox(width: 16),
        // 内容信息
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 标题
              Text(
                history.title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 8),
              // 类型特定信息
              _buildTypeSpecificInfo(history),
              const SizedBox(height: 4),
              // 时间
              Text(
                history.formattedDate,
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey[600],
                ),
              ),
            ],
          ),
        ),
        // 更多操作
        IconButton(
          icon: const Icon(Icons.more_vert),
          onPressed: () => _showMoreMenu(context, history),
        ),
      ],
    ),
  );
}
```

## 存储结构设计

### 目录结构
```
app_documents/
├── shared_content/          # 分享内容
│   ├── 20240120_143022/
│   │   ├── content.json
│   │   ├── messages.json
│   │   └── images/
│   └── ...
├── audio_content/           # 录音内容
│   ├── 20240120_150000/
│   │   ├── audio.json       # 录音元数据
│   │   ├── recording.wav    # 音频文件
│   │   ├── waveform.json    # 波形数据
│   │   └── marks.json       # 标记数据
│   └── ...
└── unified_index.db         # 统一索引数据库
```

### 录音元数据格式 (audio.json)
```json
{
  "id": "audio_20240120_150000",
  "title": "会议录音 - 项目讨论",
  "recordedAt": "2024-01-20T15:00:00.000Z",
  "duration": 1800000,
  "format": "wav",
  "sampleRate": 44100,
  "channels": 1,
  "bitDepth": 16,
  "fileSize": 15728640
}
```

## 模块接口设计

### 统一历史服务接口
```dart
abstract class UnifiedHistoryService {
  Future<List<UnifiedHistory>> getAllHistory();
  Future<List<UnifiedHistory>> getHistoryByType(ContentType type);
  Future<UnifiedHistory?> getHistoryById(String id);
  Future<void> deleteHistory(String id);
  
  // 分享内容特有方法
  Future<SharedContent?> getSharedContent(String id);
  
  // 录音内容特有方法
  Future<AudioContent?> getAudioContent(String id);
}
```

### 录音服务接口
```dart
abstract class AudioRecordingService {
  Future<String> startRecording();
  Future<AudioContent> stopRecording(String title);
  Future<void> addMark(String audioId, Duration position, String? label);
  Future<List<double>> getWaveformData(String audioId);
}
```

## 实现优先级

### 阶段1：数据模型统一 (高优先级)
1. 创建 `UnifiedHistory` 模型
2. 创建 `AudioContent` 和 `AudioMark` 模型
3. 扩展现有存储服务支持录音内容

### 阶段2：UI组件重构 (高优先级)
1. 重构历史列表组件支持多类型卡片
2. 实现录音卡片的视觉设计
3. 添加类型筛选功能

### 阶段3：录音功能集成 (中优先级)
1. 集成录音页面到主应用
2. 实现录音内容的保存和加载
3. 添加音频播放页面

### 阶段4：功能增强 (低优先级)
1. 添加搜索和筛选功能
2. 实现批量操作
3. 添加导出功能

## 技术约束

### 性能考虑
- 音频文件较大，需要懒加载
- 波形数据预计算并缓存
- 历史列表分页加载

### 兼容性保证
- 现有分享功能完全不受影响
- 数据库结构向后兼容
- API接口保持稳定

## 风险评估

### 技术风险
- **中等**：音频文件存储空间管理
- **低**：UI性能影响（通过懒加载解决）
- **低**：数据迁移复杂度（新增字段，无破坏性变更）

### 用户体验风险
- **低**：学习成本（视觉区分明确）
- **低**：操作复杂度（保持现有交互模式）

---

**设计原则遵循**：
- ✅ **好品味**：统一的数据结构，消除类型判断的特殊情况
- ✅ **不破坏用户空间**：现有分享功能完全兼容
- ✅ **实用主义**：解决真实的多内容类型管理需求
- ✅ **简洁性**：模块职责清晰，接口简洁明了