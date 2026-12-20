import 'package:material_ui/material_ui.dart';

import '../../app_state.dart';
import '../../data/models.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'herb_detail_page.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _PathPreset {
  const _PathPreset({
    required this.badge,
    required this.title,
    required this.description,
    required this.icon,
    required this.accent,
    required this.soft,
    required this.filterBuilder,
  });

  final String badge;
  final String title;
  final String description;
  final IconData icon;
  final Color accent;
  final Color soft;
  final HerbFilter Function() filterBuilder;
}

final List<_PathPreset> _pathPresets = [
  _PathPreset(
    badge: '中焦',
    title: '脾胃 · 湿阻中焦',
    description: '从脾胃归经与湿阻中焦病机切入，先看化湿、燥湿、健脾与行气。',
    icon: Icons.water_rounded,
    accent: AppColors.amber,
    soft: AppColors.amberSoft,
    filterBuilder: () => HerbFilter(
      loci: {'jingluo': {'脾', '胃'}},
      bingjiCodes: {'bj_008'},
    ),
  ),
  _PathPreset(
    badge: '中焦',
    title: '肝胆 · 肝郁气滞',
    description: '以肝胆归经 + 肝郁气滞病机，从疏肝、理气、解郁切入。',
    icon: Icons.account_tree_outlined,
    accent: AppColors.jade,
    soft: AppColors.jadeSoft,
    filterBuilder: () => HerbFilter(
      loci: {'jingluo': {'肝', '胆'}},
      bingjiCodes: {'bj_001'},
    ),
  ),
  _PathPreset(
    badge: '上焦',
    title: '心神 · 安神候选',
    description: '从心与心包归经出发，再叠加安神功效；养心、重镇、解郁同列。',
    icon: Icons.nightlight_outlined,
    accent: AppColors.plum,
    soft: AppColors.plumSoft,
    filterBuilder: () => HerbFilter(
      loci: {'jingluo': {'心', '心包'}},
      effectCats: {'安神'},
    ),
  ),
  _PathPreset(
    badge: '下焦',
    title: '下焦 · 下焦湿热',
    description: '以“下焦湿热”病机为入口；三焦归属不预置，避免由归经反推。',
    icon: Icons.grain_rounded,
    accent: AppColors.blue,
    soft: AppColors.blueSoft,
    filterBuilder: () => HerbFilter(
      bingjiCodes: {'bj_012'},
    ),
  ),
];

class _DashboardData {
  const _DashboardData({
    required this.stats,
    required this.featured,
    required this.refs,
    required this.pathMatches,
  });

  final DashboardStats stats;
  final List<HerbData> featured;
  final List<RefEntry> refs;
  final List<List<HerbData>> pathMatches;
}

class _DashboardPageState extends State<DashboardPage> {
  late Future<_DashboardData> _future;
  final _searchController = TextEditingController();
  final _searchFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  Future<_DashboardData> _load() async {
    final repo = appState.repo;
    final statsFuture = repo.stats();
    final herbsFuture = repo.allHerbs();
    final refsFuture = repo.refs();
    final stats = await statsFuture;
    final herbs = await herbsFuture;
    final refs = await refsFuture;
    final pathResults = await Future.wait(_pathPresets.map((p) => repo.search(p.filterBuilder())));
    final wanted = ['黄芩', '附子', '干姜', '桔梗', '半夏', '柴胡'];
    final featured = <HerbData>[];
    for (final name in wanted) {
      final hit = herbs.where((h) => h.nameCn == name);
      if (hit.isNotEmpty) featured.add(hit.first);
    }
    return _DashboardData(stats: stats, featured: featured, refs: refs, pathMatches: pathResults);
  }

  void _submitSearch(String value) {
    final q = value.trim();
    appState.openSearch(HerbFilter(query: q));
  }

  void _applyQuickFilter(HerbFilter filter) {
    appState.openSearch(filter);
  }

  void _openHerb(HerbData herb) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => HerbDetailPage(herbId: herb.id)));
  }

  void _retry() {
    setState(() => _future = _load());
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_DashboardData>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const LoadingPane();
        }
        if (snapshot.hasError) {
          return ErrorPane(message: snapshot.error.toString(), onRetry: _retry);
        }
        final data = snapshot.data!;
        return LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final innerWidth = (width - pagePadding(context).horizontal).clamp(0.0, 1320.0);
            return SingleChildScrollView(
              padding: pagePadding(context),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1320),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      PageHeader(
                        kicker: '诊疗工作台 · OVERVIEW',
                        title: '辨证有经纬，用药有出处',
                        subtitle: '性味、归经、功效、病机与引经分开存清楚，再用组合检索找候选——不把“归经”当“引经”，也不把候选当处方结论。',
                        action: _StatusChip(storageLabel: appState.storageLabel),
                      ),
                      const SizedBox(height: 22),
                      _HeroPathCard(width: innerWidth),
                      const SizedBox(height: 18),
                      _buildQuickSearch(innerWidth),
                      const SizedBox(height: 20),
                      _buildStats(data.stats, innerWidth),
                      const SizedBox(height: 32),
                      SectionTitle(
                        title: '常见辨证路径',
                        subtitle: '一键带入筛选条件，再按功效权重查看候选；也可以进入四步辨证取药。',
                        trailing: TextButton.icon(
                          onPressed: () => appState.openGuided(),
                          icon: const Icon(Icons.route_outlined, size: 17),
                          label: const Text('四步取药'),
                        ),
                      ),
                      const SizedBox(height: 14),
                      _buildPathGrid(data.pathMatches, innerWidth),
                      const SizedBox(height: 32),
                      if (innerWidth >= 960)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(flex: 6, child: _buildFeatured(data.featured)),
                            const SizedBox(width: 20),
                            Expanded(flex: 5, child: _buildProvenance(data.refs, data.stats)),
                          ],
                        )
                      else ...[
                        _buildFeatured(data.featured),
                        const SizedBox(height: 20),
                        _buildProvenance(data.refs, data.stats),
                      ],
                      const SizedBox(height: 26),
                      Center(
                        child: Text(
                          '本草经纬 · 仅作学习与组合检索辅助，不构成诊疗或用药建议',
                          style: sansStyle(size: 11.5, color: AppColors.textFaint, height: 1.5),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildQuickSearch(double width) {
    return PaperCard(
      padding: EdgeInsets.all(width >= 720 ? 16 : 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchController,
                  focusNode: _searchFocus,
                  onSubmitted: _submitSearch,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: '按药名、别名、功效原文、主治或病机快速查找…',
                    prefixIcon: const Padding(
                      padding: EdgeInsets.only(left: 4, right: 6),
                      child: Icon(Icons.search_rounded, color: AppColors.inkSoft),
                    ),
                    prefixIconConstraints: const BoxConstraints(minWidth: 40),
                    fillColor: AppColors.paper,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: AppColors.inkSoft, width: 1.4),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              ElevatedButton.icon(
                onPressed: () => _submitSearch(_searchController.text),
                icon: const Icon(Icons.arrow_forward_rounded, size: 17),
                label: const Text('检索'),
              ),
            ],
          ),
          const SizedBox(height: 11),
          Wrap(
            spacing: 8,
            runSpacing: 7,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text('试试看', style: sansStyle(size: 11.5, color: AppColors.textFaint, weight: FontWeight.w500)),
              FilterPill(
                label: '归肺经的清热药',
                selected: true,
                accent: AppColors.ink,
                onTap: () => _applyQuickFilter(HerbFilter(
                  effectCats: {'清热'},
                  loci: {'jingluo': {'肺'}},
                )),
              ),
              FilterPill(
                label: '温燥药材',
                accent: AppColors.amber,
                onTap: () => _applyQuickFilter(HerbFilter(
                  tags: {'qi': {'qi_wen', 'qi_re'}, 'zaorun': {'zaorun_zao'}},
                )),
              ),
              FilterPill(
                label: '肝郁气滞',
                accent: AppColors.jade,
                onTap: () => _applyQuickFilter(HerbFilter(query: '肝郁气滞')),
              ),
              FilterPill(
                label: '引经报使',
                accent: AppColors.cinnabar,
                onTap: () => _applyQuickFilter(HerbFilter(guideRoles: {'yinjing'})),
              ),
              FilterPill(
                label: '黄芩',
                accent: AppColors.blue,
                onTap: () => _applyQuickFilter(HerbFilter(query: '黄芩')),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStats(DashboardStats s, double width) {
    final cards = [
      _StatSpec('示例药材', '${s.herbs}', '味', Icons.local_florist_outlined, AppColors.jade, AppColors.jadeSoft),
      _StatSpec('功效词条', '${s.effectTerms}', '个', Icons.auto_awesome_outlined, AppColors.cinnabar, AppColors.cinnabarSoft),
      _StatSpec('药性记录', '${s.propertyLinks}', '条', Icons.tune_rounded, AppColors.amber, AppColors.amberSoft),
      _StatSpec('病机词条', '${s.bingjiTerms}', '个', Icons.account_tree_outlined, AppColors.blue, AppColors.blueSoft),
      _StatSpec('文献出处', '${s.references}', '条', Icons.auto_stories_outlined, AppColors.plum, AppColors.plumSoft),
    ];
    final columns = width >= 1080 ? 5 : (width >= 700 ? 3 : 2);
    const gap = 12.0;
    final itemWidth = (width - gap * (columns - 1)) / columns;
    return Wrap(
      spacing: gap,
      runSpacing: gap,
      children: [
        for (final c in cards)
          SizedBox(
            width: itemWidth,
            child: PaperCard(
              padding: const EdgeInsets.all(15),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(color: c.soft, borderRadius: BorderRadius.circular(11)),
                    child: Icon(c.icon, size: 18, color: c.accent),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Flexible(
                              child: Text(c.value,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: serifStyle(size: 25, height: 1.15, color: AppColors.text)),
                            ),
                            const SizedBox(width: 4),
                            Text(c.unit, style: sansStyle(size: 11, color: AppColors.textMuted)),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(c.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: sansStyle(size: 12, color: AppColors.textMuted)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildPathGrid(List<List<HerbData>> matches, double width) {
    final columns = width >= 1080 ? 4 : (width >= 650 ? 2 : 1);
    const gap = 14.0;
    final itemWidth = (width - gap * (columns - 1)) / columns;
    return Wrap(
      spacing: gap,
      runSpacing: gap,
      children: [
        for (var i = 0; i < _pathPresets.length; i++)
          SizedBox(
            width: itemWidth,
            child: _PathCard(
              preset: _pathPresets[i],
              matches: matches[i],
              onTap: () => appState.openSearch(_pathPresets[i].filterBuilder()),
            ),
          ),
      ],
    );
  }

  Widget _buildFeatured(List<HerbData> featured) {
    return PaperCard(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionTitle(
            title: '药材速览',
            subtitle: '每味药都是一组可追溯的证据，而不是一段自由文本。',
            trailing: TextButton(
              onPressed: () => appState.openLibrary(),
              child: const Text('全部药材 →'),
            ),
          ),
          const SizedBox(height: 8),
          for (final h in featured) _FeaturedHerbRow(herb: h, onTap: () => _openHerb(h)),
        ],
      ),
    );
  }

  Widget _buildProvenance(List<RefEntry> refs, DashboardStats stats) {
    return PaperCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionTitle(
            title: '数据与出处',
            subtitle: '先看证据从哪里来，再看它能回答什么。',
          ),
          const SizedBox(height: 14),
          const InfoNote(
            text: '内置的是示例库，不是权威药典：性味归经与功效按通行教材表述归并，未逐条核对原典；走守、燥润等扩展标签为低置信度示例。用药前请核对权威资料与医嘱。',
            color: AppColors.amberSoft,
            icon: Icons.museum_outlined,
            iconColor: AppColors.amber,
          ),
          const SizedBox(height: 12),
          for (final r in refs.take(4))
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    margin: const EdgeInsets.only(top: 3),
                    width: 22,
                    height: 22,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: AppColors.paperDark, borderRadius: BorderRadius.circular(7)),
                    child: Text('${r.id}', style: sansStyle(size: 11, weight: FontWeight.w600, color: AppColors.textMuted)),
                  ),
                  const SizedBox(width: 9),
                  Expanded(child: Text(r.title, style: sansStyle(size: 12.5, color: AppColors.textSoft, height: 1.55))),
                ],
              ),
            ),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: Text('共 ${stats.propertyLinks} 条药性记录 · ${stats.effectLinks} 条功效证据 · ${stats.guides} 条引导记录',
                    style: sansStyle(size: 11.5, color: AppColors.textFaint, height: 1.6)),
              ),
              TextButton(onPressed: () => appState.openDictionary(), child: const Text('文献与字典 →')),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatSpec {
  const _StatSpec(this.label, this.value, this.unit, this.icon, this.accent, this.soft);
  final String label;
  final String value;
  final String unit;
  final IconData icon;
  final Color accent;
  final Color soft;
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.storageLabel});
  final String storageLabel;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
      decoration: BoxDecoration(
        color: AppColors.paperLight,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.lineSoft),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 7, height: 7, decoration: const BoxDecoration(color: Color(0xFF5C9E7E), shape: BoxShape.circle)),
          const SizedBox(width: 8),
          Text(storageLabel, style: sansStyle(size: 12, weight: FontWeight.w500, color: AppColors.textSoft)),
        ],
      ),
    );
  }
}

class _HeroPathCard extends StatelessWidget {
  const _HeroPathCard({required this.width});
  final double width;

  @override
  Widget build(BuildContext context) {
    final showFlow = width >= 840;
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF1B4A3D), Color(0xFF12382E), Color(0xFF0D2A23)],
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              right: -10,
              bottom: -46,
              child: Text('经', style: serifStyle(size: 190, color: AppColors.paperLight.withValues(alpha: 0.035), height: 1.0)),
            ),
            Padding(
              padding: EdgeInsets.all(width >= 720 ? 26 : 20),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(width: 22, height: 1.4, color: const Color(0xFFE0BE80)),
                            const SizedBox(width: 8),
                            Text('你的常用路径',
                                style: sansStyle(size: 11.5, weight: FontWeight.w600, color: const Color(0xFFE6C68B), height: 1.4).copyWith(letterSpacing: 1.4)),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text('三焦辨证 · 取药路径', style: serifStyle(size: width >= 720 ? 27 : 23, color: AppColors.paperLight, height: 1.35)),
                        const SizedBox(height: 8),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 600),
                          child: Text(
                            '先定三焦；中焦分脾胃或肝胆，上焦可专看心神。再选病机与功效，主用候选按权重自动排在前面。',
                            style: sansStyle(size: 13.2, color: AppColors.paperLight.withValues(alpha: 0.7), height: 1.7),
                          ),
                        ),
                        const SizedBox(height: 18),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            ElevatedButton.icon(
                              onPressed: () => appState.openGuided(),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.paperLight,
                                foregroundColor: AppColors.ink,
                                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                              ),
                              icon: const Icon(Icons.route_outlined, size: 18),
                              label: const Text('开始辨证取药'),
                            ),
                            OutlinedButton.icon(
                              onPressed: () => appState.openSearch(),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.paperLight,
                                side: BorderSide(color: AppColors.paperLight.withValues(alpha: 0.28)),
                                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                              ),
                              icon: const Icon(Icons.tune_rounded, size: 17),
                              label: const Text('自由组合检索'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (showFlow) ...[
                    const SizedBox(width: 24),
                    const SizedBox(width: 272, child: _FlowPanel()),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FlowPanel extends StatelessWidget {
  const _FlowPanel();

  @override
  Widget build(BuildContext context) {
    const steps = [
      ('01', '定三焦', '上焦 · 中焦 · 下焦'),
      ('02', '分脏腑', '脾胃 / 肝胆 · 心神'),
      ('03', '抓病机与功效', '湿阻中焦 · 肝郁气滞…'),
      ('04', '看权重选主药', '主用 ●●● 排在前面'),
    ];
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 15, 16, 13),
      decoration: BoxDecoration(
        color: AppColors.paperLight.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.paperLight.withValues(alpha: 0.09)),
      ),
      child: Column(
        children: [
          for (var i = 0; i < steps.length; i++) ...[
            Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: i == steps.length - 1 ? const Color(0xFFE5C48A) : AppColors.paperLight.withValues(alpha: 0.09),
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.paperLight.withValues(alpha: 0.12)),
                  ),
                  child: Text(steps[i].$1,
                      style: sansStyle(size: 10.5, weight: FontWeight.w700, color: i == steps.length - 1 ? AppColors.inkDeep : AppColors.paperLight.withValues(alpha: 0.8))),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(steps[i].$2, style: sansStyle(size: 13, weight: FontWeight.w600, color: AppColors.paperLight, height: 1.4)),
                      Text(steps[i].$3, style: sansStyle(size: 10.8, color: AppColors.paperLight.withValues(alpha: 0.48), height: 1.5)),
                    ],
                  ),
                ),
              ],
            ),
            if (i != steps.length - 1)
              Padding(
                padding: const EdgeInsets.only(left: 14),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Container(width: 1.2, height: 10, color: AppColors.paperLight.withValues(alpha: 0.16)),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _PathCard extends StatelessWidget {
  const _PathCard({required this.preset, required this.matches, required this.onTap});
  final _PathPreset preset;
  final List<HerbData> matches;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final preview = matches.take(3).map((h) => h.nameCn).join('、');
    return PaperCard(
      onTap: onTap,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(color: preset.soft, borderRadius: BorderRadius.circular(11)),
                child: Icon(preset.icon, size: 19, color: preset.accent),
              ),
              const SizedBox(width: 10),
              TagBadge(label: preset.badge, background: preset.soft, foreground: preset.accent, fontSize: 11.5),
              const Spacer(),
              Icon(Icons.north_east_rounded, size: 16, color: AppColors.textFaint),
            ],
          ),
          const SizedBox(height: 14),
          Text(preset.title, style: serifStyle(size: 18, height: 1.4)),
          const SizedBox(height: 6),
          SizedBox(
            height: 42,
            child: Text(preset.description, maxLines: 2, overflow: TextOverflow.ellipsis, style: sansStyle(size: 12.5, color: AppColors.textMuted, height: 1.65)),
          ),
          const SizedBox(height: 11),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(color: AppColors.paper, borderRadius: BorderRadius.circular(10)),
            child: Row(
              children: [
                Text('${matches.length} 味候选', style: sansStyle(size: 11.5, weight: FontWeight.w600, color: preset.accent)),
                if (preview.isNotEmpty) ...[
                  Container(width: 1, height: 11, margin: const EdgeInsets.symmetric(horizontal: 8), color: AppColors.line),
                  Expanded(
                    child: Text(preview, maxLines: 1, overflow: TextOverflow.ellipsis, style: sansStyle(size: 11.5, color: AppColors.textMuted)),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FeaturedHerbRow extends StatelessWidget {
  const _FeaturedHerbRow({required this.herb, required this.onTap});
  final HerbData herb;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final effects = herb.distinctEffects.take(3).map((e) => e.label).join(' · ');
    final nature = [...herb.qiLabels, ...herb.weiLabels].join(' / ');
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 4),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: AppColors.inkMist, borderRadius: BorderRadius.circular(12)),
              child: Text(herb.nameCn.characters.first, style: serifStyle(size: 20, color: AppColors.ink, height: 1.1)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(herb.nameCn, maxLines: 1, overflow: TextOverflow.ellipsis, style: serifStyle(size: 16.5, height: 1.35)),
                      ),
                      const SizedBox(width: 8),
                      if (nature.isNotEmpty)
                        Flexible(
                          child: Text(nature, maxLines: 1, overflow: TextOverflow.ellipsis, style: sansStyle(size: 11.5, color: AppColors.textMuted)),
                        ),
                      if (herb.hasGuide) ...[
                        const SizedBox(width: 7),
                        const TagBadge(label: '引导', background: AppColors.cinnabarSoft, foreground: AppColors.cinnabar, fontSize: 10.5, padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2)),
                      ],
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    [if (herb.organs.isNotEmpty) '归${herb.organs.take(4).join('、')}经', if (effects.isNotEmpty) effects].join('  ·  '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: sansStyle(size: 12, color: AppColors.textMuted, height: 1.5),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Icon(Icons.chevron_right_rounded, size: 19, color: AppColors.textFaint),
          ],
        ),
      ),
    );
  }
}
