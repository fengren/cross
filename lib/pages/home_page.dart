import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../models/shared_content.dart';
import '../widgets/content_editor.dart';
import '../widgets/content_history.dart';
import '../widgets/loading_widget.dart';
import '../widgets/settings_sidebar.dart';
import '../widgets/message_snackbar.dart';
import '../widgets/import_confirm_dialog.dart';
import '../services/share_receiver_service.dart';
import '../services/mail_service.dart';
import '../services/clipboard_service.dart';
import '../services/local_storage_service.dart';
import '../theme/app_theme.dart';

/// 主页面 - 管理分享内容的历史记录和操作
class HomePage extends StatefulWidget {
  const HomePage({super.key});
  
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final ShareReceiverService _shareService = ShareReceiverService();
  final MailService _mailService = MailService();
  final ClipboardService _clipboardService = ClipboardService();
  final LocalStorageService _storageService = LocalStorageService();
  List<SharedContent> _sharedContents = [];
  bool _isLoading = true;
  bool _showSettingsSidebar = false;
  final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
  
  @override
  void initState() {
    super.initState();
    _initializeServices();
  }
  
  @override
  void dispose() {
    _shareService.dispose();
    _mailService.dispose();
    _clipboardService.dispose();
    _storageService.close();
    super.dispose();
  }
  
  /// 初始化服务
  Future<void> _initializeServices() async {
    try {
      debugPrint('应用启动，开始初始化服务');
      // 初始化分享接收服务
      _shareService.initialize();
      debugPrint('分享接收服务初始化完成');
      
      // 初始化邮件服务
      _mailService.initialize();
      debugPrint('邮件服务初始化完成');
      
      // 监听新的分享内容
      _shareService.sharedContentStream.listen((content) {
        debugPrint('收到新的分享内容: ${content.id}');
        _handleNewSharedContent(content);
      });
      
      // 监听邮件内容
      _mailService.mailContentStream.listen((content) {
        debugPrint('收到新的邮件内容: ${content.id}');
        _handleNewSharedContent(content);
      });
      
      // 监听剪切板内容
      _clipboardService.clipboardContentStream.listen((content) {
        debugPrint('收到新的剪切板内容: ${content.id}');
        _handleNewSharedContent(content);
      });
      
      // 检查初始分享内容
      final initialContent = await _shareService.checkInitialSharedContent();
      if (initialContent != null) {
        debugPrint('发现初始分享内容');
        _handleNewSharedContent(initialContent);
      }
      
      // 检查初始邮件内容
      final initialMailContent = await _mailService.checkInitialMailContent();
      if (initialMailContent != null) {
        debugPrint('发现初始邮件内容');
        _handleNewSharedContent(initialMailContent);
      }
      
      // 加载历史分享内容
      await _loadSharedContents();
    } catch (e) {
      debugPrint('初始化服务失败: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }
  
  /// 处理新的分享内容
  Future<void> _handleNewSharedContent(SharedContent content) async {
    try {
      debugPrint('开始处理新分享内容: ${content.id}');
      
      // 保存到本地存储
      await _storageService.saveSharedContent(content);
      debugPrint('内容保存成功');
      
      // 更新UI
      if (mounted) {
        setState(() {
          _sharedContents.insert(0, content);
        });
        
        // 延迟跳转到编辑器，确保Navigator已经准备好
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            _navigateToEditor(content);
          }
        });
      }
    } catch (e) {
      debugPrint('处理新分享内容失败: $e');
    }
  }
  
  /// 加载分享内容
  Future<void> _loadSharedContents() async {
    try {
      final history = await _storageService.getShareHistory();
      final contents = <SharedContent>[];
      
      for (final record in history) {
        final content = await _storageService.loadSharedContent(record.directoryPath);
        if (content != null) {
          contents.add(content);
        }
      }
      
      if (mounted) {
        setState(() {
          _sharedContents = contents;
        });
      }
    } catch (e) {
      debugPrint('加载分享内容失败: $e');
    }
  }
  
  /// 导航到编辑器
  void _navigateToEditor(SharedContent content) {
    // 使用GlobalKey来获取正确的Navigator context
    final navigatorContext = navigatorKey.currentContext;
    if (navigatorContext != null) {
      Navigator.of(navigatorContext).push(
        MaterialPageRoute(
          builder: (context) => Scaffold(
            body: Container(
              decoration: const BoxDecoration(
                gradient: AppTheme.surfaceGradient,
              ),
              child: SafeArea(
                child: ContentEditor(
                  initialContent: content,
                  onSave: (editedContent) {
                    // 保存编辑后的内容
                    _storageService.saveSharedContent(editedContent);
                    
                    // 更新列表
                    final index = _sharedContents.indexWhere((c) => c.id == editedContent.id);
                    if (index != -1) {
                      setState(() {
                        _sharedContents[index] = editedContent;
                      });
                    }
                    
                    // 返回上一页
                    Navigator.of(navigatorContext).pop();
                  },
                ),
              ),
            ),
          ),
        ),
      );
    }
  }
  
  /// 从剪切板导入内容
  Future<void> _importFromClipboard() async {
    try {
      debugPrint('开始从剪切板导入内容');
      
      // 检查剪切板是否有内容
      final bool hasContent = await _clipboardService.hasClipboardContent();
      
      if (!hasContent) {
        MessageSnackbar.show(context, '剪切板为空', isError: true);
        return;
      }
      
      // 获取剪切板内容预览
      final String preview = await _clipboardService.getClipboardPreview();
      
      // 显示确认对话框
      final bool? confirmed = await ImportConfirmDialog.show(context, preview);
      
      if (confirmed != true) {
        return;
      }
      
      // 直接获取剪切板文本并创建内容
      final String? text = await _clipboardService.getClipboardText();
      
      if (text == null || text.isEmpty) {
        MessageSnackbar.show(context, '剪切板内容为空', isError: true);
        return;
      }
      
      // 创建SharedContent对象
      final SharedContent content = SharedContent(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        text: text,
        images: [],
        receivedAt: DateTime.now(),
        sourceApp: '剪切板',
        localDirectory: 'clipboard_${DateTime.now().millisecondsSinceEpoch}',
      );
      
      // 保存到本地存储
      await _storageService.saveSharedContent(content);
      
      // 更新UI
      if (mounted) {
        setState(() {
          _sharedContents.insert(0, content);
        });
      }
      
      MessageSnackbar.show(context, '剪切板内容导入成功');
    } catch (e) {
      debugPrint('从剪切板导入内容失败: $e');
      MessageSnackbar.show(context, '剪切板内容导入失败: ${e.toString()}', isError: true);
    }
  }
  
  /// 删除内容
  Future<void> _deleteContent(SharedContent content) async {
    try {
      debugPrint('开始删除内容: ${content.id}');
      
      // 从本地存储删除
      await _storageService.deleteShareRecord(content.id);
      
      // 从UI列表中移除
      if (mounted) {
        setState(() {
          _sharedContents.removeWhere((c) => c.id == content.id);
        });
      }
    } catch (e) {
      debugPrint('删除内容失败: $e');
      MessageSnackbar.show(context, '删除失败，请重试', isError: true);
    }
  }
  
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: AppTheme.surfaceGradient,
            ),
            child: SafeArea(
              child: Column(
                children: [
                  _buildCustomAppBar(),
                  Expanded(child: _buildBody()),
                ],
              ),
            ),
          ),
          // 设置侧边栏
          if (_showSettingsSidebar)
            Positioned.fill(
              child: Container(
                color: Colors.black.withOpacity(0.3),
                child: Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () {
                          setState(() {
                            _showSettingsSidebar = false;
                          });
                        },
                        child: Container(color: Colors.transparent),
                      ),
                    ),
                    SettingsSidebar(
                      onClose: () {
                        setState(() {
                          _showSettingsSidebar = false;
                        });
                      },
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCustomAppBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              gradient: AppTheme.primaryGradient,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.share,
              color: Colors.white,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '分享历史',
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  '管理您的分享内容',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).textTheme.bodyMedium?.color?.withOpacity(0.7),
                  ),
                ),
              ],
            ),
          ),
          Row(
            children: [
              // 导入按钮
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      blurRadius: 10,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: GestureDetector(
                  onTap: _importFromClipboard,
                  child: Icon(
                    Icons.content_paste_outlined,
                    color: Theme.of(context).textTheme.bodyMedium?.color,
                    size: 20,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              // 设置按钮
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      blurRadius: 10,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: GestureDetector(
                  onTap: () {
                    setState(() {
                      _showSettingsSidebar = true;
                    });
                  },
                  child: Icon(
                    Icons.settings_outlined,
                    color: Theme.of(context).textTheme.bodyMedium?.color,
                    size: 20,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
  
  Widget _buildBody() {
    if (_isLoading) {
      return const LoadingWidget(
        message: '正在初始化分享服务...',
        size: 60,
      );
    }
    
    return ContentHistory(
      sharedContents: _sharedContents,
      onContentSelected: (content) {
        _navigateToEditor(content);
      },
      onContentDeleted: (content) {
        _deleteContent(content);
      },
    );
  }
}
