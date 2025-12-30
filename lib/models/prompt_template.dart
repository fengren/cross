/// 提示词模板
class PromptTemplate {
  final String id;
  final String name;
  final String content;
  final String integrationName;
  final bool isDefault;
  final DateTime createdAt;
  final DateTime updatedAt;
  
  const PromptTemplate({
    required this.id,
    required this.name,
    required this.content,
    required this.integrationName,
    this.isDefault = false,
    required this.createdAt,
    required this.updatedAt,
  });
  
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'content': content,
      'integrationName': integrationName,
      'isDefault': isDefault,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
    };
  }
  
  factory PromptTemplate.fromJson(Map<String, dynamic> json) {
    return PromptTemplate(
      id: json['id'] as String,
      name: json['name'] as String,
      content: json['content'] as String,
      integrationName: json['integrationName'] as String,
      isDefault: json['isDefault'] as bool? ?? false,
      createdAt: DateTime.parse(json['createdAt'] as String),
      updatedAt: DateTime.parse(json['updatedAt'] as String),
    );
  }
  
  /// 复制并修改模板
  PromptTemplate copyWith({
    String? id,
    String? name,
    String? content,
    String? integrationName,
    bool? isDefault,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return PromptTemplate(
      id: id ?? this.id,
      name: name ?? this.name,
      content: content ?? this.content,
      integrationName: integrationName ?? this.integrationName,
      isDefault: isDefault ?? this.isDefault,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
  
  /// 创建默认提示词
  static PromptTemplate createDefault(String integrationName) {
    final now = DateTime.now();
    return PromptTemplate(
      id: 'default_${integrationName.toLowerCase()}_${now.millisecondsSinceEpoch}',
      name: '默认场景',
      content: _getDefaultPrompt(integrationName),
      integrationName: integrationName,
      isDefault: true,
      createdAt: now,
      updatedAt: now,
    );
  }
  
  /// 获取默认提示词内容
  static String _getDefaultPrompt(String integrationName) {
    switch (integrationName.toLowerCase()) {
      case 'notion':
        return '''请将以下分享内容整理成结构化的笔记格式：

{content}

要求：
1. 提取关键信息和要点
2. 使用清晰的标题和段落
3. 如果有URL，保留原始链接
4. 保持内容的完整性和准确性
5. 使用Markdown格式
6. 添加适当的标签和分类''';
      case 'jira':
        return '''请将以下分享内容转换为Jira工单描述：

{content}

要求：
1. 识别问题类型和优先级
2. 提取关键信息作为工单标题
3. 详细描述问题或需求
4. 提供复现步骤（如适用）
5. 建议解决方案（如适用）''';
      case 'slack':
        return '''请将以下分享内容转换为适合Slack的格式：

{content}

要求：
1. 保持简洁明了
2. 突出关键信息
3. 使用适当的表情符号
4. 保持专业但友好的语调
5. 如有必要，添加相关标签''';
      case 'trello':
        return '''请将以下分享内容转换为Trello卡片：

{content}

要求：
1. 创建简洁的卡片标题
2. 详细描述任务或想法
3. 识别相关的检查清单项目
4. 建议适当的标签
5. 设置优先级（如适用）''';
      default:
        return '''请处理以下分享内容：

{content}

要求：
1. 提取关键信息
2. 保持内容完整性
3. 使用清晰的结构
4. 保持原始意图''';
    }
  }
}
