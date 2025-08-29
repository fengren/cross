import 'package:flutter/material.dart';
import '../models/shared_content.dart';
import '../models/chat_message.dart';
import '../services/share_receiver_service.dart';
import '../services/local_storage_service.dart';
import '../services/content_parser.dart';
import '../widgets/chat_display_widget.dart';
import '../widgets/share_history_list_widget.dart';

/// 分享接收主页面
class ShareReceiverPage extends StatefulWidget {
  const ShareReceiverPage({super.key});
  
  @override
  State<ShareReceiverPage> createState() => _ShareReceiverPageState();
}

class _ShareReceiverPageState extends State<ShareReceiverPage> with TickerProviderStateMixin {
  late TabController _tabController;
  
  final ShareReceiverService _shareService = ShareReceiverServiceImpl();
  final LocalStorageService _storageService = LocalStorageServiceImpl();
  final ContentParser _contentParser = ContentParserImpl();
  
  SharedContent? _currentSharedContent;
  List<ChatMessage> _currentMessages = [];
  bool _isProcessingShare = false;
  String? _shareError;
  
  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _initializeShareReceiver();
  }
  
  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }
  
  Future<void> _initializeShareReceiver() async {
    try {
      // 初始化存储服务
      await _storageService.initialize();
      
      // 监听分享数据流
      _shareService.sharedContentStream.listen(
        (sharedContent) {
          if (sharedContent != null) {
            _handleSharedContent(sharedContent);
          }
        },
        onError: (error) {
          setState(() {
            _shareError = '接收分享数据失败: $error';
          });
        },
      );
      
      // 检查初始分享数据
      final initialContent = await _shareService.getInitialSharedContent();
      if (initialContent != null) {
        _handleSharedContent(initialContent);
      }
    } catch (e) {
      setState(() {
        _shareError = '初始化失败: $e';
      });
    }
  }
  
  Future<void> _handleSharedContent(SharedContent content) async {
    setState(() {
      _isProcessingShare = true;
      _shareError = null;
    });
    
    try {
      // 保存分享内容到本地
      await _storageService.saveSharedContent(content);
      
      // 解析为聊天消息
      final messages = _contentParser.parseSharedContent(content);
      
      setState(() {
        _currentSharedContent = content;
        _currentMessages = messages;
        _isProcessingShare = false;
        // 切换到聊天展示标签页
        _tabController.animateTo(0);
      });
      
      // 显示成功提示
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('成功接收分享内容，共${messages.length}条消息'),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      setState(() {
        _shareError = '处理分享内容失败: $e';
        _isProcessingShare = false;
      });
    }
  }
  
  Future<void> _loadHistoryContent(ShareHistory history) async {
    try {
      setState(() {
        _isProcessingShare = true;
        _shareError = null;
      });
      
      // 从历史记录加载内容
        final historyRecord = await _storageService.getShareHistoryById(history.id);
        if (historyRecord != null) {
          // 根据历史记录重建 SharedContent
          final content = SharedContent(
            id: historyRecord.id,
            text: null, // 需要从本地文件读取
            images: [], // 需要从本地目录读取
            receivedAt: historyRecord.createdAt,
            sourceApp: 'history',
            localDirectory: historyRecord.directoryPath,
          );
          final messages = _contentParser.parseSharedContent(content);
        
        setState(() {
          _currentSharedContent = content;
          _currentMessages = messages;
          _isProcessingShare = false;
          // 切换到聊天展示标签页
          _tabController.animateTo(0);
        });
      } else {
        setState(() {
          _shareError = '无法加载历史记录内容';
          _isProcessingShare = false;
        });
      }
    } catch (e) {
      setState(() {
        _shareError = '加载历史记录失败: $e';
        _isProcessingShare = false;
      });
    }
  }
  
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('分享接收器'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(
              icon: Icon(Icons.chat_bubble_outline),
              text: '聊天记录',
            ),
            Tab(
              icon: Icon(Icons.history),
              text: '历史记录',
            ),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildChatTab(),
          _buildHistoryTab(),
        ],
      ),
    );
  }
  
  Widget _buildChatTab() {
    if (_isProcessingShare) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text('正在处理分享内容...'),
          ],
        ),
      );
    }
    
    if (_shareError != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.error_outline,
              size: 64,
              color: Colors.red[300],
            ),
            const SizedBox(height: 16),
            Text(
              _shareError!,
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                color: Colors.red[600],
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () {
                setState(() {
                  _shareError = null;
                });
                _initializeShareReceiver();
              },
              child: const Text('重试'),
            ),
          ],
        ),
      );
    }
    
    if (_currentMessages.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.share_outlined,
              size: 64,
              color: Colors.grey[400],
            ),
            const SizedBox(height: 16),
            Text(
              '等待分享内容',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                color: Colors.grey[600],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '从其他应用（如微信）分享聊天记录到此应用',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Colors.grey[500],
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }
    
    return ChatDisplayWidget(
      messages: _currentMessages,
      title: _currentSharedContent != null 
          ? _contentParser.generateHistoryTitle(_currentSharedContent!)
          : null,
    );
  }
  
  Widget _buildHistoryTab() {
    return ShareHistoryListWidget(
      onHistoryTap: _loadHistoryContent,
      onHistoryDelete: (history) {
        // 如果删除的是当前显示的内容，清空聊天显示
        if (_currentSharedContent?.id == history.id) {
          setState(() {
            _currentSharedContent = null;
            _currentMessages = [];
          });
        }
      },
    );
  }
}