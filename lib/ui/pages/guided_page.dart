import 'package:material_ui/material_ui.dart';

import '../../app_state.dart';
import '../../data/catalog.dart';
import '../../data/models.dart';
import '../palette.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'herb_detail_page.dart';

class _FocusOption {
  const _FocusOption({
    required this.key,
    required this.label,
    required this.organs,
    required this.description,
    required this.bingjiCodes,
    required this.effectCats,
  });

  final String key;
  final String label;
  final Set<String> organs;
  final String description;
  final List<String> bingjiCodes;
  final List<String> effectCats;
}

class _SanjiaoSpec {
  const _SanjiaoSpec({
    required this.name,
    required this.tagline,
    required this.icon,
    required this.accent,
    required this.soft,
    required this.focuses,
  });

  final String name;
  final String tagline;
  final IconData icon;
  final Color accent;
  final Color soft;
  final List<_FocusOption> focuses;
}

const _sanjiaoSpecs = <String, _SanjiaoSpec>{
  '上焦': _SanjiaoSpec(
    name: '上焦',
    tagline: '心肺 · 心神',
    icon: Icons.air_rounded,
    accent: AppColors.blue,
    soft: AppColors.blueSoft,
    focuses: [
      _FocusOption(
        key: 'upper_heart',
        label: '心神',
        organs: {'心', '心包'},
        description: '上焦 · 心神：以心、心包定位，重点看养心、重镇、解郁与清心。',
        bingjiCodes: ['bj_017', 'bj_021'],
        effectCats: ['安神'],
      ),
      _FocusOption(
        key: 'upper_lung',
        label: '肺',
        organs: {'肺'},
        description: '上焦 · 肺：以肺经定位，常配化痰止咳、解表、清热等功效。',
        bingjiCodes: ['bj_004', 'bj_015', 'bj_016'],
        effectCats: ['化痰止咳', '解表', '清热'],
      ),
    ],
  ),
  '中焦': _SanjiaoSpec(
    name: '中焦',
    tagline: '脾胃 · 肝胆',
    icon: Icons.landscape_outlined,
    accent: AppColors.amber,
    soft: AppColors.amberSoft,
    focuses: [
      _FocusOption(
        key: 'middle_spleen',
        label: '脾胃',
        organs: {'脾', '胃'},
        description: '中焦 · 脾胃：湿阻、气滞、食积、痞塞是这里最常见的入口。',
        bingjiCodes: ['bj_008', 'bj_009', 'bj_003', 'bj_006', 'bj_014', 'bj_023'],
        effectCats: ['祛湿', '理气', '消食', '补虚'],
      ),
      _FocusOption(
        key: 'middle_liver',
        label: '肝胆',
        organs: {'肝', '胆'},
        description: '中焦 · 肝胆：肝郁气滞、郁而化火、肝胆湿热与气滞血瘀分层来看。',
        bingjiCodes: ['bj_001', 'bj_002', 'bj_011', 'bj_019', 'bj_020'],
        effectCats: ['理气', '活血', '清热'],
      ),
    ],
  ),
  '下焦': _SanjiaoSpec(
    name: '下焦',
    tagline: '肝肾 · 膀胱 · 胞宫',
    icon: Icons.water_drop_outlined,
    accent: AppColors.jade,
    soft: AppColors.jadeSoft,
    focuses: [
      _FocusOption(
        key: 'lower_liver_kidney',
        label: '肝肾',
        organs: {'肝', '肾'},
        description: '下焦 · 肝肾：多从补益肝肾、活血通络、清利湿热等方向筛选。',
        bingjiCodes: ['bj_020', 'bj_019', 'bj_012'],
        effectCats: ['补虚', '活血', '祛湿'],
      ),
      _FocusOption(
        key: 'lower_bowel',
        label: '膀胱与肠道',
        organs: {'膀胱', '大肠', '小肠'},
        description: '下焦 · 膀胱与肠道（含小肠、大肠）：关注湿热、气滞、腑气不通与食积。',
        bingjiCodes: ['bj_012', 'bj_013', 'bj_007', 'bj_005', 'bj_023'],
        effectCats: ['祛湿', '泻下', '理气', '清热'],
      ),
      _FocusOption(
        key: 'lower_uterus',
        label: '胞宫',
        // 胞宫（女子胞）没有独立归经；这里用妇科常用的肝、脾、肾关联归经
        // 加功效做检索入口，绝不把它们宣称为“胞宫专属归经/专属药”。
        organs: {'肝', '肾', '脾'},
        description: '下焦 · 胞宫（女子胞）：胞宫无单独归经；以肝、脾、肾关联归经 + 活血、止血、清热、祛湿、补虚、理气等妇科常用功效作入口，仍须按证核对，不等于“胞宫专属药”。',
        bingjiCodes: ['bj_001', 'bj_002', 'bj_012', 'bj_019', 'bj_020', 'bj_022', 'bj_025'],
        effectCats: ['活血', '止血', '清热', '祛湿', '补虚', '理气'],
      ),
    ],
  ),
};

class GuidedPage extends StatefulWidget {
  const GuidedPage({super.key});

  @override
  State<GuidedPage> createState() => _GuidedPageState();
}

class _GuidedPageState extends State<GuidedPage> {
  String? _sanjiao;
  String? _focusKey;
  final Set<String> _bingji = {};
  final Set<String> _effectCats = {};
  List<DictEntry> _bingjiDict = [];
  List<DictEntry> _effectDict = [];
  List<HerbData> _results = [];
  bool _catalogReady = false;
  bool _searching = false;
  bool _showAllBingji = false;
  String? _error;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _loadCatalog();
  }

  Future<void> _loadCatalog() async {
    try {
      final bingjiFuture = appState.repo.bingjiDict();
      final effectFuture = appState.repo.effectDict();
      final bingji = await bingjiFuture;
      final effects = await effectFuture;
      if (!mounted) return;
      setState(() {
        _bingjiDict = bingji;
        _effectDict = effects;
        _catalogReady = true;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error.toString());
    }
  }

  _SanjiaoSpec? get _spec => _sanjiao == null ? null : _sanjiaoSpecs[_sanjiao];
  _FocusOption? get _focus {
    final spec = _spec;
    if (spec == null || _focusKey == null) return null;
    for (final f in spec.focuses) {
      if (f.key == _focusKey) return f;
    }
    return null;
  }

  HerbFilter? _buildFilter() {
    final s = _sanjiao;
    if (s == null) return null;
    final filter = HerbFilter(sortKey: 'smart');
    // The three-burner step chooses the candidate organ system; the demo data
    // does not pretend every herb has a fixed sanjiao label.
    filter.loci['jingluo'] = _activeOrgans();
    if (_bingji.isNotEmpty) filter.bingjiCodes.addAll(_bingji);
    if (_effectCats.isNotEmpty) filter.effectCats.addAll(_effectCats);
    return filter;
  }

  Set<String> _activeOrgans() {
    final spec = _spec;
    if (spec == null) return {};
    final f = _focus;
    if (f != null) return {...f.organs};
    return {for (final item in spec.focuses) ...item.organs};
  }

  Future<void> _runSearch() async {
    final filter = _buildFilter();
    final gen = ++_generation;
    if (filter == null) {
      setState(() {
        _results = [];
        _searching = false;
        _error = null;
      });
      return;
    }
    setState(() {
      _searching = true;
      _error = null;
    });
    try {
      final results = await appState.repo.search(filter);
      if (!mounted || gen != _generation) return;
      setState(() {
        _results = results;
        _searching = false;
      });
    } catch (error) {
      if (!mounted || gen != _generation) return;
      setState(() {
        _error = error.toString();
        _searching = false;
      });
    }
  }

  void _chooseSanjiao(String s) {
    if (_sanjiao == s) return;
    setState(() {
      _sanjiao = s;
      _focusKey = null;
      _bingji.clear();
      _effectCats.clear();
      _showAllBingji = false;
    });
    _runSearch();
  }

  void _chooseFocus(String? key) {
    if (_focusKey == key) return;
    setState(() {
      _focusKey = key;
      _bingji.clear();
      _showAllBingji = false;
    });
    _runSearch();
  }

  void _toggleBingji(String code) {
    setState(() {
      if (!_bingji.add(code)) _bingji.remove(code);
    });
    _runSearch();
  }

  void _toggleEffectCat(String cat) {
    setState(() {
      if (!_effectCats.add(cat)) _effectCats.remove(cat);
    });
    _runSearch();
  }

  void _reset() {
    _generation++;
    setState(() {
      _sanjiao = null;
      _focusKey = null;
      _bingji.clear();
      _effectCats.clear();
      _showAllBingji = false;
      _results = [];
      _searching = false;
      _error = null;
    });
  }

  void _continueInSearch() {
    final filter = _buildFilter();
    if (filter == null) {
      showSnack(context, '请先选择上焦、中焦或下焦', error: true);
      return;
    }
    appState.openSearch(filter);
  }

  void _openHerb(int id) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => HerbDetailPage(herbId: id)));
  }

  String _pathSummary() {
    final parts = <String>[];
    if (_sanjiao != null) parts.add(_sanjiao!);
    final f = _focus;
    if (f != null) parts.add(f.label);
    for (final code in _bingji) {
      for (final b in _bingjiDict) {
        if (b.code == code) {
          parts.add(b.label);
          break;
        }
      }
    }
    for (final cat in _effectCats) {
      parts.add('$cat类功效');
    }
    return parts.join(' → ');
  }

  List<DictEntry> _bingjiToShow() {
    final f = _focus;
    final recommended = f?.bingjiCodes ?? const <String>[];
    final all = _bingjiDict;
    if (_showAllBingji || recommended.isEmpty) return all;
    final rec = all.where((b) => recommended.contains(b.code)).toList();
    final selectedOthers = all.where((b) => _bingji.contains(b.code) && !recommended.contains(b.code));
    return [...rec, ...selectedOthers];
  }

  bool _bingjiRecommended(String code) => _focus?.bingjiCodes.contains(code) ?? false;

  List<DictEntry> _effectsToShow() {
    final recommended = _focus?.effectCats ?? const <String>[];
    final cats = uniqueStrings(_effectDict.map((e) => e.cat));
    final others = cats.where((c) => !recommended.contains(c)).toList()
      ..sort((a, b) {
        final ia = kEffectCategoryOrder.indexOf(a);
        final ib = kEffectCategoryOrder.indexOf(b);
        if (ia == -1 && ib == -1) return a.compareTo(b);
        if (ia == -1) return 1;
        if (ib == -1) return -1;
        return ia.compareTo(ib);
      });
    final ordered = <String>[
      ...recommended.where(cats.contains),
      ...others,
    ];
    return [
      for (final c in ordered)
        DictEntry(code: c, label: c, cat: c, usage: _effectDict.where((e) => e.cat == c).length),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (_error != null && _bingjiDict.isEmpty) {
          return ErrorPane(message: _error!, onRetry: _loadCatalog);
        }
        if (!_catalogReady) return const LoadingPane();
        final wide = constraints.maxWidth >= 1020;
        if (wide) {
          final pad = pagePadding(context);
          return Padding(
            padding: EdgeInsets.fromLTRB(pad.left, 32, pad.right, 26),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const _GuidedHeader(),
                const SizedBox(height: 20),
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        width: 466,
                        child: PaperCard(
                          padding: EdgeInsets.zero,
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
                            child: _buildSetupPanel(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 20),
                      Expanded(child: _buildResultsPane(scrollable: true)),
                    ],
                  ),
                ),
              ],
            ),
          );
        }
        return SingleChildScrollView(
          padding: pagePadding(context),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _GuidedHeader(),
              const SizedBox(height: 16),
              PaperCard(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
                child: _buildSetupPanel(),
              ),
              const SizedBox(height: 18),
              _buildResultsPane(scrollable: false),
            ],
          ),
        );
      },
    );
  }

  Widget _stepHeader(String number, String title, String subtitle, {bool done = false}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 30,
          height: 30,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: done ? AppColors.ink : AppColors.inkMist,
            shape: BoxShape.circle,
          ),
          child: Text(number, style: sansStyle(size: 11, weight: FontWeight.w700, color: done ? AppColors.paperLight : AppColors.ink)),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: serifStyle(size: 17.5, height: 1.4)),
              const SizedBox(height: 2),
              Text(subtitle, style: sansStyle(size: 12, color: AppColors.textMuted, height: 1.55)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSetupPanel() {
    final spec = _spec;
    final focus = _focus;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _stepHeader('01', '定三焦', '先判断病位的大方向；上焦可专看心神，中焦分脾胃与肝胆。', done: _sanjiao != null),
        const SizedBox(height: 12),
        Row(
          children: [
            for (final entry in _sanjiaoSpecs.entries) ...[
              if (entry.key != '上焦') const SizedBox(width: 8),
              Expanded(
                child: _SanjiaoTile(
                  spec: entry.value,
                  selected: _sanjiao == entry.key,
                  onTap: () => _chooseSanjiao(entry.key),
                ),
              ),
            ],
          ],
        ),
        if (spec != null) ...[
          const SizedBox(height: 9),
          Text(
            _sanjiao == '中焦'
                ? '中焦是常见主战场：脾胃多湿、滞、食积；肝胆多郁、火、湿热与血瘀。'
                : _sanjiao == '上焦'
                    ? '上焦肺看外邪与痰咳，心神看失眠、心悸、神志与瘀阻。'
                    : '下焦注意湿热、气化、肝肾不足与胞宫（女子胞）相关病机；三焦是独立坐标，不能由归经反推。',
            style: sansStyle(size: 11.5, color: AppColors.textMuted, height: 1.65),
          ),
        ],
        const SizedBox(height: 18),
        SoftDivider(color: AppColors.lineSoft),
        const SizedBox(height: 16),
        Opacity(
          opacity: spec == null ? 0.45 : 1,
          child: IgnorePointer(
            ignoring: spec == null,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _stepHeader('02', '分脏腑', '按你熟悉的中焦再分脾胃 / 肝胆；也可暂不细分。', done: focus != null),
                const SizedBox(height: 11),
                if (spec != null) ...[
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final f in spec.focuses)
                        _FocusChip(
                          label: f.label,
                          organs: f.organs.join(' · '),
                          selected: _focusKey == f.key,
                          accent: spec.accent,
                          onTap: () => _chooseFocus(f.key),
                        ),
                      _FocusChip(
                        label: '暂不细分',
                        organs: '仅按三焦',
                        selected: _focusKey == null,
                        accent: spec.accent,
                        onTap: () => _chooseFocus(null),
                      ),
                    ],
                  ),
                  if (focus != null) ...[
                    const SizedBox(height: 9),
                    InfoNote(
                      text: focus.description,
                      color: spec.soft.withValues(alpha: 0.7),
                      iconColor: spec.accent,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                  ],
                ] else
                  Text('请先选择上焦、中焦或下焦。', style: sansStyle(size: 12.5, color: AppColors.textFaint)),
                const SizedBox(height: 18),
                SoftDivider(color: AppColors.lineSoft),
                const SizedBox(height: 16),
                _stepHeader('03', '抓病机与功效', '可选，多选时组内任一命中即可；不选则按三焦与脏腑定位直接排权重。', done: _bingji.isNotEmpty || _effectCats.isNotEmpty),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Text('病机', style: sansStyle(size: 12.5, weight: FontWeight.w700, color: AppColors.textSoft)),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        _focus?.bingjiCodes.isNotEmpty == true && !_showAllBingji ? '先列本路径常见病机' : '全部病机',
                        style: sansStyle(size: 11.5, color: AppColors.textFaint),
                      ),
                    ),
                    if (_focus?.bingjiCodes.isNotEmpty == true)
                      TextButton(
                        onPressed: () => setState(() => _showAllBingji = !_showAllBingji),
                        style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2)),
                        child: Text(_showAllBingji ? '只看常见' : '全部 ${_bingjiDict.length} 个', style: const TextStyle(fontSize: 11.5)),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 7,
                  runSpacing: 7,
                  children: [
                    for (final b in _bingjiToShow())
                      FilterPill(
                        label: b.label,
                        dense: true,
                        accent: AppColors.blue,
                        selected: _bingji.contains(b.code),
                        leading: _bingjiRecommended(b.code) ? Icons.auto_awesome_rounded : null,
                        tooltip: _bingjiRecommended(b.code) ? '本路径常见病机' : null,
                        onTap: () => _toggleBingji(b.code),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Text('功效大类', style: sansStyle(size: 12.5, weight: FontWeight.w700, color: AppColors.textSoft)),
                    const SizedBox(width: 6),
                    Expanded(child: Text('带 ✦ 的是本路径常用方向', style: sansStyle(size: 11.5, color: AppColors.textFaint))),
                  ],
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 7,
                  runSpacing: 7,
                  children: [
                    for (final e in _effectsToShow())
                      FilterPill(
                        label: e.label,
                        dense: true,
                        accent: effectAccent(e.label),
                        selected: _effectCats.contains(e.label),
                        trailing: (_focus?.effectCats.contains(e.label) ?? false)
                            ? Icon(Icons.auto_awesome_rounded, size: 10, color: _effectCats.contains(e.label) ? AppColors.paperLight : effectAccent(e.label))
                            : null,
                        tooltip: (_focus?.effectCats.contains(e.label) ?? false) ? '本路径推荐方向' : null,
                        onTap: () => _toggleEffectCat(e.label),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        SoftDivider(color: AppColors.lineSoft),
        const SizedBox(height: 15),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            ElevatedButton.icon(
              onPressed: _sanjiao == null ? null : _continueInSearch,
              icon: const Icon(Icons.tune_rounded, size: 17),
              label: const Text('在组合检索中继续筛选'),
            ),
            TextButton.icon(
              onPressed: _sanjiao == null ? null : _reset,
              icon: const Icon(Icons.restart_alt_rounded, size: 16),
              label: const Text('重置路径'),
            ),
          ],
        ),
        const SizedBox(height: 7),
        Text('你的路径会原样转成检索条件，方便继续加药性、归经或引导关系交叉验证。',
            style: sansStyle(size: 11, color: AppColors.textFaint, height: 1.55)),
      ],
    );
  }

  Widget _buildResultsPane({required bool scrollable}) {
    final spec = _spec;
    final accent = spec?.accent ?? AppColors.inkSoft;
    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text('候选主药', style: serifStyle(size: 25, height: 1.3)),
            const SizedBox(width: 10),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Text(
                  _sanjiao == null ? '等待定三焦' : (_searching ? '正在按权重排序…' : '共 ${_results.length} 味 · 按匹配权重排序'),
                  style: sansStyle(size: 12.5, color: AppColors.textMuted, height: 1.5),
                ),
              ),
            ),
            if (scrollable) _buildWeightLegend(),
          ],
        ),
        if (_sanjiao != null) ...[
          const SizedBox(height: 9),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(color: accent.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(11)),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.route_outlined, size: 16, color: accent),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('当前路径：${_pathSummary()}', style: sansStyle(size: 12.5, weight: FontWeight.w600, color: AppColors.textSoft, height: 1.55)),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 11),
        const InfoNote(
          text: '这里只按病机、功效所属大类与定位权重排候选。用药仍须结合寒热虚实、炮制、剂量与禁忌，不能把排序当作处方。',
          icon: Icons.fact_check_outlined,
          color: AppColors.amberSoft,
          iconColor: AppColors.amber,
          padding: EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: AnimatedOpacity(
            opacity: _searching ? 1 : 0,
            duration: const Duration(milliseconds: 160),
            child: const LinearProgressIndicator(minHeight: 2.2, color: AppColors.gold, backgroundColor: AppColors.lineSoft),
          ),
        ),
      ],
    );
    final Widget body;
    if (_sanjiao == null) {
      body = _buildIntroPlaceholder();
    } else if (_error != null) {
      body = ErrorPane(message: _error!, onRetry: _runSearch, title: '候选加载失败');
    } else if (_searching && _results.isEmpty) {
      body = const LoadingPane(message: '正在按权重整理候选…');
    } else if (_results.isEmpty) {
      body = EmptyPane(
        icon: Icons.filter_alt_off_outlined,
        title: '这条路径暂时没有候选',
        message: '示例库对三焦与病机的覆盖有限。可以去掉某个病机或功效条件，或到组合检索里放宽三焦。',
        action: OutlinedButton.icon(
          onPressed: () {
            setState(() {
              _bingji.clear();
              _effectCats.clear();
              _focusKey = null;
            });
            _runSearch();
          },
          icon: const Icon(Icons.restart_alt_rounded, size: 17),
          label: const Text('放宽到仅按三焦'),
        ),
      );
    } else {
      final cards = <Widget>[];
      for (var i = 0; i < _results.length; i++) {
        if (i > 0) cards.add(const SizedBox(height: 11));
        cards.add(_GuidedCandidateCard(
          rank: i + 1,
          herb: _results[i],
          effectCats: _effectCats,
          bingjiCodes: _bingji,
          onTap: () => _openHerb(_results[i].id),
        ));
      }
      body = scrollable
          ? ListView.separated(
              padding: const EdgeInsets.only(bottom: 18),
              itemCount: _results.length,
              separatorBuilder: (_, _) => const SizedBox(height: 11),
              itemBuilder: (_, i) => _GuidedCandidateCard(
                rank: i + 1,
                herb: _results[i],
                effectCats: _effectCats,
                bingjiCodes: _bingji,
                onTap: () => _openHerb(_results[i].id),
              ),
            )
          : Column(children: cards);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        const SizedBox(height: 10),
        if (scrollable) Expanded(child: body) else body,
      ],
    );
  }

  Widget _buildWeightLegend() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _legendDot(AppColors.cinnabar, '主用'),
        const SizedBox(width: 8),
        _legendDot(AppColors.amber, '常用'),
        const SizedBox(width: 8),
        _legendDot(AppColors.jade, '兼用'),
      ],
    );
  }

  Widget _legendDot(Color color, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 6, height: 6, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 3),
        Text(text, style: sansStyle(size: 10.8, color: AppColors.textMuted)),
      ],
    );
  }

  Widget _buildIntroPlaceholder() {
    final items = [
      (Icons.looks_one_outlined, '先定三焦', '在上方点选上焦、中焦或下焦，定位大方向。'),
      (Icons.account_tree_outlined, '再分脏腑', '例如中焦再分脾胃或肝胆，上焦可专看心神。'),
      (Icons.tune_rounded, '按病机与功效排序', '可选常见病机与功效大类，主用、常用会自动排在前面。'),
    ];
    return PaperCard(
      color: AppColors.paperLight.withValues(alpha: 0.7),
      padding: const EdgeInsets.fromLTRB(22, 26, 22, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const SealMark(size: 38, char: '证', color: AppColors.inkSoft),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('从三焦开始，不急着背功效清单', style: serifStyle(size: 20, height: 1.4)),
                    const SizedBox(height: 3),
                    Text('你的习惯是“证 → 三焦 → 细分脏腑 → 主药”，这里按同一顺序组织。', style: sansStyle(size: 12.5, color: AppColors.textMuted, height: 1.6)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const SizedBox(height: 13),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(color: AppColors.inkMist, borderRadius: BorderRadius.circular(10)),
                  child: Icon(items[i].$1, size: 17, color: AppColors.ink),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(items[i].$2, style: sansStyle(size: 13.5, weight: FontWeight.w600, color: AppColors.text, height: 1.5)),
                      const SizedBox(height: 1),
                      Text(items[i].$3, style: sansStyle(size: 12.3, color: AppColors.textMuted, height: 1.6)),
                    ],
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 20),
          InfoNote(
            text: '三焦步骤只用于确定病位与候选脏腑。示例库不预置每味药的三焦归属（避免由归经生推），实际筛选使用脏腑归经 + 病机 / 功效；三焦记录可在药材详情中自行补录。',
            color: AppColors.jadeSoft,
            iconColor: AppColors.jade,
          ),
        ],
      ),
    );
  }
}

class _GuidedHeader extends StatelessWidget {
  const _GuidedHeader();

  @override
  Widget build(BuildContext context) {
    return const PageHeader(
      kicker: '辨证取药 · THREE BURNERS',
      title: '三焦为纲，脏腑为目，权重分主次',
      subtitle: '证 → 三焦 → 细分脏腑 → 主药。中焦分脾胃与肝胆，上焦可直接从心神入手；病机与功效只作筛选入口，最终仍要核对原文主治。',
    );
  }
}

class _SanjiaoTile extends StatelessWidget {
  const _SanjiaoTile({required this.spec, required this.selected, required this.onTap});
  final _SanjiaoSpec spec;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.fromLTRB(11, 13, 10, 12),
          decoration: BoxDecoration(
            color: selected ? spec.accent.withValues(alpha: 0.10) : AppColors.paper,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: selected ? spec.accent : AppColors.lineSoft, width: selected ? 1.4 : 1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(color: selected ? spec.accent : spec.soft, borderRadius: BorderRadius.circular(9)),
                    child: Icon(spec.icon, size: 16, color: selected ? AppColors.paperLight : spec.accent),
                  ),
                  const Spacer(),
                  Icon(selected ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded, size: 17, color: selected ? spec.accent : AppColors.line),
                ],
              ),
              const SizedBox(height: 9),
              Text(spec.name, style: serifStyle(size: 17, color: selected ? spec.accent : AppColors.text, height: 1.35)),
              const SizedBox(height: 2),
              Text(spec.tagline, maxLines: 1, overflow: TextOverflow.ellipsis, style: sansStyle(size: 11, color: AppColors.textMuted, height: 1.5)),
            ],
          ),
        ),
      ),
    );
  }
}

class _FocusChip extends StatelessWidget {
  const _FocusChip({required this.label, required this.organs, required this.selected, required this.accent, required this.onTap});
  final String label;
  final String organs;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: selected ? accent : AppColors.paper,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: selected ? accent : AppColors.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: sansStyle(size: 13.5, weight: FontWeight.w600, color: selected ? AppColors.paperLight : AppColors.text, height: 1.4)),
              const SizedBox(height: 1),
              Text(organs, style: sansStyle(size: 10.8, color: selected ? AppColors.paperLight.withValues(alpha: 0.75) : AppColors.textMuted, height: 1.45)),
            ],
          ),
        ),
      ),
    );
  }
}

class _GuidedCandidateCard extends StatelessWidget {
  const _GuidedCandidateCard({
    required this.rank,
    required this.herb,
    required this.effectCats,
    required this.bingjiCodes,
    required this.onTap,
  });

  final int rank;
  final HerbData herb;
  final Set<String> effectCats;
  final Set<String> bingjiCodes;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final effects = herb.distinctEffects;
    final bingji = herb.distinctBingji;
    final shownEffects = effects.take(5).toList();
    final shownBingji = bingji.take(4).toList();
    final topColor = rank <= 3 ? AppColors.cinnabar : AppColors.inkSoft;
    return PaperCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: rank <= 3 ? AppColors.cinnabarSoft : AppColors.paper,
              shape: BoxShape.circle,
              border: Border.all(color: rank <= 3 ? AppColors.cinnabar.withValues(alpha: 0.3) : AppColors.line),
            ),
            child: Text('$rank', style: serifStyle(size: 14, color: topColor, height: 1.1)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 3,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(herb.nameCn, style: serifStyle(size: 20, height: 1.35)),
                          if (herb.isVariant) VariantBadge(herb: herb, fontSize: 10),
                          if (herb.hasGuide)
                            const TagBadge(label: '引导', icon: Icons.alt_route_rounded, background: AppColors.cinnabarSoft, foreground: AppColors.cinnabarDark, fontSize: 10.5, padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Icon(Icons.chevron_right_rounded, size: 19, color: AppColors.textFaint),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  [
                    ...[...herb.qiLabels, ...herb.weiLabels],
                    if (herb.organs.isNotEmpty) '归${herb.organs.take(4).join('、')}经',
                    ...herb.sanjiao,
                  ].join(' · '),
                  style: sansStyle(size: 11.8, color: AppColors.textMuted, height: 1.55),
                ),
                const SizedBox(height: 9),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final e in shownEffects)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: effectCats.contains(e.cat) ? effectAccent(e.cat).withValues(alpha: 0.12) : AppColors.paper,
                          borderRadius: BorderRadius.circular(7),
                          border: Border.all(color: effectCats.contains(e.cat) ? effectAccent(e.cat).withValues(alpha: 0.42) : AppColors.lineSoft),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(e.label, style: sansStyle(size: 12, weight: effectCats.contains(e.cat) ? FontWeight.w600 : FontWeight.w500, color: AppColors.text, height: 1.35)),
                            const SizedBox(width: 5),
                            LevelDots(lv: e.lv, showLabel: false, size: 5.5, gap: 2),
                          ],
                        ),
                      ),
                    if (effects.length > shownEffects.length)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 2),
                        child: Text('+${effects.length - shownEffects.length}', style: sansStyle(size: 11.5, color: AppColors.textFaint)),
                      ),
                  ],
                ),
                if (shownBingji.isNotEmpty) ...[
                  const SizedBox(height: 9),
                  Wrap(
                    spacing: 6,
                    runSpacing: 5,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text('病机', style: sansStyle(size: 11, weight: FontWeight.w700, color: AppColors.textMuted)),
                      for (final b in shownBingji)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                          decoration: BoxDecoration(
                            color: bingjiCodes.contains(b.code) ? AppColors.blue.withValues(alpha: 0.14) : Colors.transparent,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: bingjiCodes.contains(b.code) ? AppColors.blue.withValues(alpha: 0.35) : AppColors.lineSoft),
                          ),
                          child: Text('${b.label} ${levelDots(b.lv)}',
                              style: sansStyle(size: 10.8, color: bingjiCodes.contains(b.code) ? AppColors.blue : AppColors.textMuted, height: 1.35)),
                        ),
                    ],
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
