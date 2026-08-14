import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

class DiscoverPage extends StatelessWidget {
  const DiscoverPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      children: [
        const SizedBox(height: 9),
        _DiscoverTile(
          icon: Icons.photo_library_outlined,
          color: const Color(0xFF4D83C2),
          title: '图片与视频',
          subtitle: '3 项演示媒体',
          onTap: () => _showInfo(context, '媒体索引将在导入真实归档后显示。'),
        ),
        _DiscoverTile(
          icon: Icons.folder_outlined,
          color: const Color(0xFFE49A38),
          title: '文件',
          subtitle: '2 个演示文件',
          onTap: () => _showInfo(context, '文件预览将在数据导入阶段接入。'),
        ),
        const SizedBox(height: 9),
        _DiscoverTile(
          icon: Icons.calendar_month_outlined,
          color: const Color(0xFF4C9B67),
          title: '按日期查看',
          subtitle: '快速回到某一天',
          onTap: () => _showInfo(context, '时间轴将在数据库分页完成后启用。'),
        ),
        _DiscoverTile(
          icon: Icons.data_usage_rounded,
          color: const Color(0xFF8D6BA9),
          title: '归档概览',
          subtitle: '5 个会话 · 16 条演示记录',
          onTap: () => _showInfo(context, '所有内容均为界面演示数据。'),
        ),
      ],
    );
  }

  void _showInfo(BuildContext context, String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }
}

class _DiscoverTile extends StatelessWidget {
  const _DiscoverTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      child: ListTile(
        minTileHeight: 64,
        leading: Icon(icon, color: color, size: 27),
        title: Text(title, style: const TextStyle(fontSize: 16)),
        subtitle: Text(subtitle,
            style:
                const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
        trailing:
            const Icon(Icons.chevron_right_rounded, color: Color(0xFFB4B4B4)),
        shape: const Border(
            bottom: BorderSide(color: AppColors.divider, width: .5)),
        onTap: onTap,
      ),
    );
  }
}
