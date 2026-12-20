import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import 'pages/compat_page.dart';
import 'pages/composer_page.dart';
import 'pages/dashboard_page.dart';
import 'pages/dictionary_page.dart';
import 'pages/formula_reader_page.dart';
import 'pages/guided_page.dart';
import 'pages/library_page.dart';
import 'pages/search_page.dart';
import 'theme.dart';
import 'widgets/common.dart';

class _NavEntry {
  const _NavEntry(this.section, this.label, this.icon);
  final AppSection section;
  final String label;
  final IconData icon;
}

const _workEntries = [
  _NavEntry(AppSection.dashboard, '工作台', Icons.space_dashboard_outlined),
  _NavEntry(AppSection.search, '组合检索', Icons.tune_rounded),
  _NavEntry(AppSection.guided, '辨证取药', Icons.route_outlined),
  _NavEntry(AppSection.compat, '反佐配伍', Icons.balance_outlined),
  _NavEntry(AppSection.composer, '配药台', Icons.edit_note_rounded),
  _NavEntry(AppSection.formulas, '读方', Icons.menu_book_rounded),
];

const _knowledgeEntries = [
  _NavEntry(AppSection.library, '药材库', Icons.local_florist_outlined),
  _NavEntry(AppSection.dictionary, '文献与字典', Icons.auto_stories_outlined),
];

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  void _select(AppSection section) {
    _scaffoldKey.currentState?.closeDrawer();
    appState.navigate(section);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: appState,
      builder: (context, _) {
        final width = MediaQuery.sizeOf(context).width;
        final desktop = width >= 1024;
        final body = _ContentBackground(child: _pageFor(context));
        if (desktop) {
          return Scaffold(
            body: Row(
              children: [
                SizedBox(width: 246, child: _Sidebar(selected: appState.section, onSelect: _select)),
                Expanded(child: body),
              ],
            ),
          );
        }
        return Scaffold(
          key: _scaffoldKey,
          drawer: Drawer(
            child: _Sidebar(selected: appState.section, onSelect: _select),
          ),
          appBar: AppBar(
            leading: IconButton(
              tooltip: '打开导航',
              icon: const Icon(Icons.menu_rounded),
              onPressed: () => _scaffoldKey.currentState?.openDrawer(),
            ),
            title: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SealMark(size: 30, char: '本'),
                SizedBox(width: 10),
                Text('本草经纬', style: TextStyle(fontFamily: kSerif, fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.ink)),
              ],
            ),
          ),
          body: body,
        );
      },
    );
  }

  Widget _pageFor(BuildContext context) {
    final section = appState.section;
    final Widget page;
    switch (section) {
      case AppSection.dashboard:
        page = const DashboardPage();
      case AppSection.search:
        page = const SearchPage();
      case AppSection.guided:
        page = const GuidedPage();
      case AppSection.compat:
        page = const CompatibilityPage();
      case AppSection.composer:
        page = const ComposerPage();
      case AppSection.formulas:
        page = const FormulaReaderPage();
      case AppSection.library:
        page = const LibraryPage();
      case AppSection.dictionary:
        page = const DictionaryPage();
    }
    final keyParts = <String>[
      section.name,
      '${appState.dataVersion}',
      if (section == AppSection.search) '${appState.searchRevision}',
      if (section == AppSection.compat) '${appState.compatPrincipalId}',
      if (section == AppSection.composer) '${appState.composerRevision}',
      if (section == AppSection.formulas) '${appState.readerFormulaId ?? ''}',
    ];
    return KeyedSubtree(key: ValueKey(keyParts.join('-')), child: page);
  }
}

class _ContentBackground extends StatelessWidget {
  const _ContentBackground({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFF9F5EB), AppColors.paper, Color(0xFFF2ECDF)],
        ),
      ),
      child: Stack(
        children: [
          const Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _PaperPatternPainter()))),
          Positioned.fill(child: child),
        ],
      ),
    );
  }
}

class _PaperPatternPainter extends CustomPainter {
  const _PaperPatternPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final ink = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..color = AppColors.ink.withValues(alpha: 0.035);
    final gold = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = AppColors.gold.withValues(alpha: 0.07);
    final center = Offset(size.width * 0.88, size.height * 0.06);
    for (var i = 0; i < 6; i++) {
      canvas.drawCircle(center, 110.0 + i * 58, i.isEven ? ink : gold);
    }
    // Faint meridian-like arcs at the lower left.
    final lower = Offset(-40, size.height * 0.92);
    for (var i = 0; i < 4; i++) {
      canvas.drawCircle(lower, 130.0 + i * 54, i.isEven ? gold : ink);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({required this.selected, required this.onSelect});
  final AppSection selected;
  final ValueChanged<AppSection> onSelect;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF174337), Color(0xFF0E2D25), Color(0xFF0B241E)],
        ),
      ),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 26, 18, 18),
              child: Row(
                children: [
                  const SealMark(size: 44, char: '本'),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('本草经纬', style: serifStyle(size: 23, color: AppColors.paperLight, height: 1.3)),
                        const SizedBox(height: 2),
                        Text('中医方药知识库',
                            style: sansStyle(size: 11.5, color: AppColors.paperLight.withValues(alpha: 0.52), height: 1.4).copyWith(letterSpacing: 1.1)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22),
              child: Container(height: 1, color: AppColors.paperLight.withValues(alpha: 0.08)),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.only(top: 12, bottom: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _groupLabel('诊疗工作台'),
                    for (final e in _workEntries)
                      _navItem(e, e.section == selected, () => onSelect(e.section)),
                    const SizedBox(height: 14),
                    _groupLabel('知识库维护'),
                    for (final e in _knowledgeEntries)
                      _navItem(e, e.section == selected, () => onSelect(e.section)),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 16),
              child: Container(
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  color: AppColors.paperLight.withValues(alpha: 0.055),
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(color: AppColors.paperLight.withValues(alpha: 0.07)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(color: AppColors.gold.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(9)),
                          child: const Icon(Icons.storage_rounded, size: 16, color: Color(0xFFE4C58B)),
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('本地 SQLite', style: sansStyle(size: 12.5, weight: FontWeight.w600, color: AppColors.paperLight, height: 1.35)),
                              Text('数据仅保存在此设备', style: sansStyle(size: 11, color: AppColors.paperLight.withValues(alpha: 0.5), height: 1.5)),
                            ],
                          ),
                        ),
                        Container(width: 7, height: 7, decoration: const BoxDecoration(color: Color(0xFF8BC6A4), shape: BoxShape.circle)),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text('离线可用 · v1.3.0', style: sansStyle(size: 10.5, color: AppColors.paperLight.withValues(alpha: 0.38), height: 1.4)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _groupLabel(String label) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 6),
      child: Text(label,
          style: sansStyle(size: 10.5, weight: FontWeight.w600, color: AppColors.paperLight.withValues(alpha: 0.38), height: 1.4).copyWith(letterSpacing: 1.4)),
    );
  }

  Widget _navItem(_NavEntry e, bool active, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2.5),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          hoverColor: AppColors.paperLight.withValues(alpha: 0.06),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            height: 45,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: active ? AppColors.paperLight.withValues(alpha: 0.12) : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
              border: active ? Border.all(color: AppColors.gold.withValues(alpha: 0.28)) : null,
            ),
            child: Row(
              children: [
                Icon(e.icon, size: 19, color: active ? const Color(0xFFE8C98D) : AppColors.paperLight.withValues(alpha: 0.65)),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(e.label,
                      style: sansStyle(size: 14, weight: active ? FontWeight.w600 : FontWeight.w400, color: active ? AppColors.paperLight : AppColors.paperLight.withValues(alpha: 0.72), height: 1.4)),
                ),
                if (active) Container(width: 5, height: 5, decoration: const BoxDecoration(color: Color(0xFFE8C98D), shape: BoxShape.circle)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
