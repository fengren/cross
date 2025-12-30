import 'package:flutter/material.dart';
import '../models/app_config.dart';
import '../services/jira_service.dart';
import '../services/config_service.dart';
import '../theme/app_theme.dart';

/// Jira 项目选择对话框
class JiraProjectDialog extends StatefulWidget {
  final IntegrationConfig jiraConfig;
  
  const JiraProjectDialog({
    super.key,
    required this.jiraConfig,
  });
  
  @override
  State<JiraProjectDialog> createState() => _JiraProjectDialogState();
}

class _JiraProjectDialogState extends State<JiraProjectDialog> {
  final ConfigService _configService = ConfigService();
  
  List<JiraProject> _projects = [];
  List<JiraIssueType> _issueTypes = [];
  JiraProject? _selectedProject;
  JiraIssueType? _selectedIssueType;
  
  bool _isLoading = true;
  bool _isSaving = false;
  String? _error;
  String _searchQuery = '';
  
  @override
  void initState() {
    super.initState();
    _loadProjects();
  }
  
  /// 加载项目列表
  Future<void> _loadProjects() async {
    try {
      setState(() {
        _isLoading = true;
        _error = null;
      });
      
      final projects = await JiraService.getProjects(widget.jiraConfig);
      
      if (mounted) {
        setState(() {
          _projects = projects;
          _isLoading = false;
          
          // 如果有当前配置的项目，自动选中
          final currentProjectKey = widget.jiraConfig.additionalSettings['projectKey'] as String?;
          if (currentProjectKey != null) {
            _selectedProject = projects.firstWhere(
              (p) => p.key == currentProjectKey,
              orElse: () => projects.first,
            );
          }
        });
        
        // 如果选中了项目，加载其 Issue 类型
        if (_selectedProject != null) {
          await _loadIssueTypes(_selectedProject!);
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = '加载项目列表失败: $e';
          _isLoading = false;
        });
      }
    }
  }
  
  /// 加载项目的 Issue 类型
  Future<void> _loadIssueTypes(JiraProject project) async {
    try {
      final issueTypes = await JiraService.getIssueTypes(widget.jiraConfig, project.key);
      
      if (mounted) {
        setState(() {
          _issueTypes = issueTypes;
          
          // 如果有当前配置的 Issue 类型，自动选中
          final currentIssueType = widget.jiraConfig.additionalSettings['issueType'] as String?;
          if (currentIssueType != null) {
            _selectedIssueType = issueTypes.firstWhere(
              (t) => t.name == currentIssueType,
              orElse: () => issueTypes.first,
            );
          } else {
            // 默认选择第一个
            _selectedIssueType = issueTypes.isNotEmpty ? issueTypes.first : null;
          }
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = '加载 Issue 类型失败: $e';
        });
      }
    }
  }
  
  /// 保存配置
  Future<void> _saveConfiguration() async {
    if (_selectedProject == null || _selectedIssueType == null) {
      _showError('请选择项目和 Issue 类型');
      return;
    }
    
    setState(() {
      _isSaving = true;
    });
    
    try {
      // 更新 Jira 配置
      final updatedJiraConfig = widget.jiraConfig.copyWith(
        additionalSettings: {
          ...widget.jiraConfig.additionalSettings,
          'projectKey': _selectedProject!.key,
          'projectName': _selectedProject!.name,
          'issueType': _selectedIssueType!.name,
          'availableProjects': _projects.map((p) => {
            'key': p.key,
            'name': p.name,
            'projectTypeKey': p.projectTypeKey,
            'description': p.description,
          }).toList(),
        },
      );
      
      // 获取当前配置并更新
      final currentConfig = await _configService.getConfig();
      final updatedConfig = currentConfig.copyWith(
        jiraConfig: updatedJiraConfig,
      );
      
      await _configService.saveConfig(updatedConfig);
      
      if (mounted) {
        Navigator.of(context).pop(true); // 返回 true 表示保存成功
      }
    } catch (e) {
      if (mounted) {
        _showError('保存配置失败: $e');
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }
  
  /// 显示错误
  void _showError(String message) {
    if (mounted) {
      setState(() {
        _error = message;
      });
    }
  }
  
  /// 过滤项目列表
  List<JiraProject> get _filteredProjects {
    if (_searchQuery.isEmpty) return _projects;
    
    return _projects.where((project) {
      return project.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
             project.key.toLowerCase().contains(_searchQuery.toLowerCase());
    }).toList();
  }
  
  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
      child: Container(
        width: MediaQuery.of(context).size.width * 0.8,
        height: MediaQuery.of(context).size.height * 0.8,
        constraints: const BoxConstraints(
          maxWidth: 600,
          maxHeight: 600,
          minWidth: 400,
          minHeight: 400,
        ),
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(),
            const SizedBox(height: 20),
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _buildContent(),
            ),
            const SizedBox(height: 20),
            _buildActionButtons(),
          ],
        ),
      ),
    );
  }
  
  Widget _buildHeader() {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            gradient: AppTheme.primaryGradient,
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(
            Icons.bug_report,
            color: Colors.white,
            size: 20,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '选择 Jira 项目',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                '选择默认项目和 Issue 类型',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).textTheme.bodyMedium?.color?.withOpacity(0.7),
                ),
              ),
            ],
          ),
        ),
        IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.close),
        ),
      ],
    );
  }
  
  Widget _buildContent() {
    if (_error != null) {
      return _buildErrorWidget();
    }
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSearchField(),
        const SizedBox(height: 16),
        _buildProjectList(),
        if (_selectedProject != null) ...[
          const SizedBox(height: 20),
          _buildIssueTypeSelection(),
        ],
      ],
    );
  }
  
  Widget _buildSearchField() {
    return TextField(
      decoration: InputDecoration(
        hintText: '搜索项目...',
        prefixIcon: const Icon(Icons.search),
        border: const OutlineInputBorder(),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      ),
      onChanged: (value) {
        setState(() {
          _searchQuery = value;
        });
      },
    );
  }
  
  Widget _buildProjectList() {
    final filteredProjects = _filteredProjects;
    
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '选择项目 (${filteredProjects.length})',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: ListView.builder(
              itemCount: filteredProjects.length,
              itemBuilder: (context, index) {
                final project = filteredProjects[index];
                final isSelected = _selectedProject?.key == project.key;
                
                return Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  elevation: isSelected ? 4 : 1,
                  color: isSelected 
                      ? AppTheme.primaryColor.withOpacity(0.1)
                      : null,
                  child: ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: isSelected 
                            ? AppTheme.primaryColor
                            : Colors.grey.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        project.key,
                        style: TextStyle(
                          color: isSelected ? Colors.white : Colors.grey[700],
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    title: Text(
                      project.name,
                      style: TextStyle(
                        fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                      ),
                    ),
                    subtitle: project.description != null && project.description!.isNotEmpty
                        ? Text(project.description!)
                        : Text('项目类型: ${project.projectTypeKey}'),
                    trailing: isSelected
                        ? const Icon(Icons.check_circle, color: AppTheme.primaryColor)
                        : null,
                    onTap: () async {
                      setState(() {
                        _selectedProject = project;
                        _selectedIssueType = null; // 重置 Issue 类型选择
                      });
                      
                      // 加载新项目的 Issue 类型
                      await _loadIssueTypes(project);
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
  
  Widget _buildIssueTypeSelection() {
    if (_issueTypes.isEmpty) {
      return const SizedBox.shrink();
    }
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '选择 Issue 类型',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<JiraIssueType>(
          value: _selectedIssueType,
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
            contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          ),
          items: _issueTypes.map((type) {
            return DropdownMenuItem<JiraIssueType>(
              value: type,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(type.name),
                  if (type.description.isNotEmpty)
                    Text(
                      type.description,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Colors.grey[600],
                      ),
                    ),
                ],
              ),
            );
          }).toList(),
          onChanged: (type) {
            setState(() {
              _selectedIssueType = type;
            });
          },
        ),
      ],
    );
  }
  
  Widget _buildErrorWidget() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.error_outline,
            size: 64,
            color: AppTheme.errorColor,
          ),
          const SizedBox(height: 16),
          Text(
            '加载失败',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: AppTheme.errorColor,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _error!,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: AppTheme.errorColor,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: _loadProjects,
            icon: const Icon(Icons.refresh),
            label: const Text('重试'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primaryColor,
            ),
          ),
        ],
      ),
    );
  }
  
  Widget _buildActionButtons() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        const SizedBox(width: 12),
        ElevatedButton(
          onPressed: _isSaving || _selectedProject == null || _selectedIssueType == null
              ? null
              : _saveConfiguration,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppTheme.primaryColor,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          ),
          child: _isSaving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    color: Colors.white,
                    strokeWidth: 2,
                  ),
                )
              : const Text(
                  '保存配置',
                  style: TextStyle(color: Colors.white),
                ),
        ),
      ],
    );
  }
}
