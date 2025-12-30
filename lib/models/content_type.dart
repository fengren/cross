/// 内容类型枚举
enum ContentType {
  /// 分享内容
  share,
  /// 音频内容
  audio,
}

/// 内容类型扩展方法
extension ContentTypeExtension on ContentType {
  /// 获取显示名称
  String get displayName {
    switch (this) {
      case ContentType.share:
        return '分享内容';
      case ContentType.audio:
        return '音频内容';
    }
  }

  /// 获取图标名称
  String get iconName {
    switch (this) {
      case ContentType.share:
        return 'share';
      case ContentType.audio:
        return 'audio';
    }
  }
}