import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app_state.dart';
import '../../data/catalog.dart';
import '../../data/models.dart';
import '../palette.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'herb_detail_page.dart';

class _ActiveItem {
  const _ActiveItem(this.label, this.accent, this.onRemove);
  final String label;
  final Color accent;
  final VoidCallback onRemove;
}

T? _firstWhereOrNull<T>(Iterable<T> items, bool Function(T) test) {
  for (final item in items) {
    if (test(item)) return item;
  }
  return null;
}

class SearchPage extends StatefulWidget {
  const SearchPage({super.key});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final TextEditingController _queryController = TextEditingController();
  final ScrollController _resultsController = ScrollController();
  Timer? _debounce;
  int _generation = 0;
  bool _catalogReady = false;
  bool _searching = false;
  String? _error;
  List<HerbData> _results = [];
  List<DictEntry> _effects = [];
  List<DictEntry> _tags = [];
  List<DictEntry> _bingji = [];
  String _locusTab = 'jingluo';
  bool _showMeridian = false;
  bool _showMoreTags = false;
  bool _showGuideDetail = false;
  bool _showMobileFilters = false;

  HerbFilter get _filter => appState.searchFilter;

  @override
  void initState() {
    super.initState();
    _queryController.text = _filter.query;
    _showMoreTags = _filter.tags.keys.any(kMoreTagCategories.contains);
    _showGuideDetail = _filter.guideTargets.isNotEmpty || _filter.guideDirs.isNotEmpty;
    _locusTab = kLocusSystemOrder.firstWhere(
      (sys) => (_filter.loci[sys]?.isNotEmpty ?? false),
      orElse: () => 'jingluo',
    );
    _init();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _queryController.dispose();
    _resultsController.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    setState(() {
      _catalogReady = false;
      _error = null;
    });
    try {
      final effectsFuture = appState.repo.effectDict();
      final tagsFuture = appState.repo.tagDict();
      final bingjiFuture = appState.repo.bingjiDict();
      final effects = await effectsFuture;
      final tags = await tagsFuture;
      final bingji = await bingjiFuture;
      if (!mounted) return;
      setState(() {
        _effects = effects;
        _tags = tags;
        _bingji = bingji;
        _catalogReady = true;
      });
      await _fetchResults();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _searching = false;
      });
    }
  }

  Future<void> _fetchResults() async {
    final gen = ++_generation;
    setState(() {
      _searching = true;
      _error = null;
    });
    try {
      final results = await appState.repo.search(_filter);
      if (!mounted || gen != _generation) return;
      setState(() {
        _results = results;
        _searching = false;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (_resultsController.hasClients) _resultsController.jumpTo(0);
      });
    } catch (error) {
      if (!mounted || gen != _generation) return;
      setState(() {
        _error = error.toString();
        _searching = false;
      });
    }
  }

  void _change(void Function(HerbFilter) mutate) {
    mutate(_filter);
    setState(() {});
    _fetchResults();
  }

  void _clearAll() {
    _debounce?.cancel();
    _queryController.clear();
    _filter.clear();
    setState(() {
      _showGuideDetail = false;
    });
    _fetchResults();
  }

  void _onQueryChanged(String value) {
    _filter.query = value;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 280), _fetchResults);
  }

  void _submitQuery(String value) {
    _debounce?.cancel();
    _filter.query = value.trim();
    _fetchResults();
  }

  List<_ActiveItem> _activeItems() {
    final items = <_ActiveItem>[];
    final q = _filter.query.trim();
    if (q.isNotEmpty) {
      items.add(_ActiveItem('关键词 · $q', AppColors.ink, () {
        _queryController.clear();
        _filter.query = '';
        setState(() {});
        _fetchResults();
      }));
    }
    for (final cat in _orderedEffectCats(_effects)) {
      if (_filter.effectCats.contains(cat)) {
        items.add(_ActiveItem('功效 · $cat', effectAccent(cat), () {
          _change((f) => f.effectCats.remove(cat));
        }));
      }
    }
    for (final code in _filter.effectCodes.toList()) {
      final entry = _firstWhereOrNull(_effects, (e) => e.code == code);
      items.add(_ActiveItem('功效 · ${entry?.label ?? code}', effectAccent(entry?.cat ?? ''), () {
        _change((f) => f.effectCodes.remove(code));
      }));
    }
    for (final sys in kLocusSystemOrder) {
      for (final code in (_filter.loci[sys] ?? const <String>{}).toList()) {
        items.add(_ActiveItem('${kLocusSystemLabels[sys]} · ${locusCodeLabel(sys, code)}', AppColors.ink, () {
          _change((f) {
            f.loci[sys]?.remove(code);
            if ((f.loci[sys]?.length ?? 0) < 2) f.locusAll.remove(sys);
          });
        }));
      }
    }
    for (final cat in kTagCategoryOrder) {
      for (final code in (_filter.tags[cat] ?? const <String>{}).toList()) {
        final entry = _firstWhereOrNull(_tags, (t) => t.code == code);
        items.add(_ActiveItem('${tagCategoryLabel(cat)} · ${entry?.label ?? code}', tagAccent(cat), () {
          _change((f) => f.tags[cat]?.remove(code));
        }));
      }
    }
    for (final code in _filter.bingjiCodes.toList()) {
      final entry = _firstWhereOrNull(_bingji, (b) => b.code == code);
      items.add(_ActiveItem('病机 · ${entry?.label ?? code}', AppColors.blue, () {
        _change((f) => f.bingjiCodes.remove(code));
      }));
    }
    for (final role in _filter.guideRoles.toList()) {
      items.add(_ActiveItem('引导 · ${kGuideRoleLabels[role] ?? role}', AppColors.cinnabar, () {
        _change((f) => f.guideRoles.remove(role));
      }));
    }
    for (final target in _filter.guideTargets.toList()) {
      items.add(_ActiveItem('引经目标 · $target', AppColors.cinnabar, () {
        _change((f) => f.guideTargets.remove(target));
      }));
    }
    for (final dir in _filter.guideDirs.toList()) {
      items.add(_ActiveItem('引导方向 · ${kGuideDirLabels[dir] ?? dir}', AppColors.cinnabar, () {
        _change((f) => f.guideDirs.remove(dir));
      }));
    }
    return items;
  }

  void _openHerb(HerbData herb) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => HerbDetailPage(herbId: herb.id)));
  }

  List<String> _orderedEffectCats(List<DictEntry> effects) {
    final cats = uniqueStrings(effects.map((e) => e.cat));
    cats.sort((a, b) {
      final ia = kEffectCategoryOrder.indexOf(a);
      final ib = kEffectCategoryOrder.indexOf(b);
      if (ia == -1 && ib == -1) return a.compareTo(b);
      if (ia == -1) return 1;
      if (ib == -1) return -1;
      return ia.compareTo(ib);
    });
    return cats;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 1000;
        if (_error != null && !_catalogReady) {
          return ErrorPane(message: _error!, onRetry: _init);
        }
        if (!_catalogReady) return const LoadingPane();
        return wide ? _buildWide(context) : _buildNarrow(context);
      },
    );
  }

  Widget _buildWide(BuildContext context) {
    final active = _activeItems();
    final pad = pagePadding(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(pad.left, 32, pad.right, 26),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PageHeader(
            kicker: '组合检索 · MATRIX SEARCH',
            title: '把“找一堆清热药、再挑入肺的”变成一次组合',
            subtitle: '功效、定位、药性、病机各自独立成组：组内取并集，组间取交集。结果只是候选线索，最后请回到原文主治、炮制与禁忌。',
            action: _buildCountPill(),
          ),
          const SizedBox(height: 20),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: 336,
                  child: PaperCard(
                    padding: EdgeInsets.zero,
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(17, 16, 17, 22),
                      child: _FilterPanel(
                        filter: _filter,
                        effects: _effects,
                        tags: _tags,
                        bingji: _bingji,
                        orderedEffectCats: _orderedEffectCats(_effects),
                        locusTab: _locusTab,
                        showMeridian: _showMeridian,
                        showMoreTags: _showMoreTags,
                        showGuideDetail: _showGuideDetail,
                        onLocusTab: (sys) => setState(() => _locusTab = sys),
                        onToggleMeridian: () => setState(() => _showMeridian = !_showMeridian),
                        onToggleMoreTags: () => setState(() => _showMoreTags = !_showMoreTags),
                        onToggleGuideDetail: () => setState(() => _showGuideDetail = !_showGuideDetail),
                        onChanged: _change,
                        onClear: _clearAll,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 20),
                Expanded(child: _buildResultsColumn(active, scrollable: true)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNarrow(BuildContext context) {
    final active = _activeItems();
    return SingleChildScrollView(
      padding: pagePadding(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PageHeader(
            kicker: '组合检索 · MATRIX SEARCH',
            title: '组合检索',
            subtitle: '功效、定位、药性、病机各自独立成组：组内取并集，组间取交集。结果是候选线索，请核对原文与禁忌。',
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => setState(() => _showMobileFilters = !_showMobileFilters),
                  icon: Icon(_showMobileFilters ? Icons.expand_less_rounded : Icons.tune_rounded, size: 18),
                  label: Text(_showMobileFilters ? '收起筛选条件' : '筛选条件${active.isEmpty ? '' : '（${active.length}）'}'),
                ),
              ),
              const SizedBox(width: 10),
              _buildSortMenu(),
            ],
          ),
          if (_showMobileFilters) ...[
            const SizedBox(height: 12),
            PaperCard(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
              child: _FilterPanel(
                filter: _filter,
                effects: _effects,
                tags: _tags,
                bingji: _bingji,
                orderedEffectCats: _orderedEffectCats(_effects),
                locusTab: _locusTab,
                showMeridian: _showMeridian,
                showMoreTags: _showMoreTags,
                showGuideDetail: _showGuideDetail,
                onLocusTab: (sys) => setState(() => _locusTab = sys),
                onToggleMeridian: () => setState(() => _showMeridian = !_showMeridian),
                onToggleMoreTags: () => setState(() => _showMoreTags = !_showMoreTags),
                onToggleGuideDetail: () => setState(() => _showGuideDetail = !_showGuideDetail),
                onChanged: _change,
                onClear: _clearAll,
              ),
            ),
          ],
          const SizedBox(height: 16),
          _buildResultsColumn(active, scrollable: false),
        ],
      ),
    );
  }

  Widget _buildCountPill() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 9),
      decoration: BoxDecoration(color: AppColors.paperLight, borderRadius: BorderRadius.circular(999), border: Border.all(color: AppColors.lineSoft)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_searching)
            const SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 1.8, color: AppColors.inkSoft))
          else
            const Icon(Icons.spa_outlined, size: 15, color: AppColors.jade),
          const SizedBox(width: 7),
          Text('找到 ${_results.length} 味候选', style: sansStyle(size: 12.5, weight: FontWeight.w600, color: AppColors.ink)),
        ],
      ),
    );
  }

  Widget _buildSortMenu() {
    const labels = {'smart': '综合相关度', 'weight': '功效总权重', 'name': '药名顺序'};
    return PopupMenuButton<String>(
      initialValue: _filter.sortKey,
      tooltip: '排序方式',
      onSelected: (v) {
        _filter.sortKey = v;
        setState(() {});
        _fetchResults();
      },
      itemBuilder: (_) => [
        for (final e in labels.entries)
          PopupMenuItem(
            value: e.key,
            child: Row(
              children: [
                Icon(_filter.sortKey == e.key ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                    size: 17, color: _filter.sortKey == e.key ? AppColors.ink : AppColors.textFaint),
                const SizedBox(width: 9),
                Text(e.value),
              ],
            ),
          ),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
        decoration: BoxDecoration(color: AppColors.paperLight, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.line)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.sort_rounded, size: 16, color: AppColors.textMuted),
            const SizedBox(width: 6),
            Text(labels[_filter.sortKey] ?? '综合相关度', style: sansStyle(size: 12.5, weight: FontWeight.w500, color: AppColors.textSoft)),
            const SizedBox(width: 2),
            const Icon(Icons.keyboard_arrow_down_rounded, size: 17, color: AppColors.textMuted),
          ],
        ),
      ),
    );
  }

  Widget _buildResultsColumn(List<_ActiveItem> active, {required bool scrollable}) {
    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _queryController,
          onChanged: _onQueryChanged,
          onSubmitted: _submitQuery,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: '搜药名、别名、功效原文、主治或病机…',
            prefixIcon: const Padding(
              padding: EdgeInsets.only(left: 4, right: 6),
              child: Icon(Icons.search_rounded, color: AppColors.inkSoft, size: 20),
            ),
            prefixIconConstraints: const BoxConstraints(minWidth: 40),
            suffixIcon: _filter.query.trim().isEmpty
                ? null
                : IconButton(
                    tooltip: '清空关键词',
                    onPressed: () {
                      _debounce?.cancel();
                      _queryController.clear();
                      _filter.query = '';
                      setState(() {});
                      _fetchResults();
                    },
                    icon: const Icon(Icons.close_rounded, size: 17, color: AppColors.textFaint),
                  ),
            fillColor: AppColors.paperLight,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Text.rich(
                TextSpan(
                  style: sansStyle(size: 13, color: AppColors.textMuted),
                  children: [
                    const TextSpan(text: '共 '),
                    TextSpan(text: '${_results.length}', style: serifStyle(size: 23, color: AppColors.cinnabar, height: 1.2)),
                    const TextSpan(text: ' 味候选'),
                    if (_filter.query.trim().isNotEmpty) TextSpan(text: '  ·  关键词“${_filter.query.trim()}”'),
                    if (_searching) const TextSpan(text: '  ·  更新中…'),
                  ],
                ),
              ),
            ),
            if (scrollable) _buildSortMenu(),
          ],
        ),
        if (active.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final item in active) _ActiveChip(item: item),
              TextButton.icon(
                onPressed: _clearAll,
                style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5)),
                icon: const Icon(Icons.restart_alt_rounded, size: 15),
                label: const Text('清空全部', style: TextStyle(fontSize: 12)),
              ),
            ],
          ),
        ],
        const SizedBox(height: 12),
        const InfoNote(
          text: '组合筛选得到的是“候选”，不是处方结论。归经不等于引经，走守与归经也推不出引药；请核对原文主治、剂量、炮制与配伍禁忌。',
          icon: Icons.fact_check_outlined,
          color: AppColors.amberSoft,
          iconColor: AppColors.amber,
          padding: EdgeInsets.symmetric(horizontal: 13, vertical: 10),
        ),
        const SizedBox(height: 6),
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
    final Widget list;
    if (_error != null) {
      list = ErrorPane(message: _error!, onRetry: _fetchResults, title: '检索未能完成');
    } else if (_results.isEmpty) {
      list = EmptyPane(
        icon: Icons.manage_search_rounded,
        title: '这组条件暂时没有候选',
        message: '可以去掉一项条件，或检查是否把“未收录”当成了“没有”。当前是示例库，扩展药性大多尚未录入。',
        action: OutlinedButton.icon(
          onPressed: _clearAll,
          icon: const Icon(Icons.restart_alt_rounded, size: 17),
          label: const Text('清空条件重新开始'),
        ),
      );
    } else if (scrollable) {
      list = ListView.separated(
        controller: _resultsController,
        padding: const EdgeInsets.only(bottom: 18),
        itemCount: _results.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, index) => _ResultCard(
          herb: _results[index],
          filter: _filter,
          effectLabelsByCode: {for (final e in _effects) e.code: e.label},
          onTap: () => _openHerb(_results[index]),
        ),
      );
    } else {
      list = Column(
        children: [
          for (var i = 0; i < _results.length; i++) ...[
            if (i > 0) const SizedBox(height: 12),
            _ResultCard(
              herb: _results[i],
              filter: _filter,
              effectLabelsByCode: {for (final e in _effects) e.code: e.label},
              onTap: () => _openHerb(_results[i]),
            ),
          ],
          const SizedBox(height: 18),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (scrollable) ...[header, const SizedBox(height: 6), Expanded(child: list)] else ...[header, const SizedBox(height: 6), list],
      ],
    );
  }
}

class _ActiveChip extends StatelessWidget {
  const _ActiveChip({required this.item});
  final _ActiveItem item;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: item.accent.withValues(alpha: 0.09),
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: item.onRemove,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(9, 6, 6, 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(item.label, style: sansStyle(size: 12, weight: FontWeight.w500, color: item.accent, height: 1.35)),
              const SizedBox(width: 4),
              Icon(Icons.close_rounded, size: 13, color: item.accent),
            ],
          ),
        ),
      ),
    );
  }
}

class _FilterPanel extends StatelessWidget {
  const _FilterPanel({
    required this.filter,
    required this.effects,
    required this.tags,
    required this.bingji,
    required this.orderedEffectCats,
    required this.locusTab,
    required this.showMeridian,
    required this.showMoreTags,
    required this.showGuideDetail,
    required this.onLocusTab,
    required this.onToggleMeridian,
    required this.onToggleMoreTags,
    required this.onToggleGuideDetail,
    required this.onChanged,
    required this.onClear,
  });

  final HerbFilter filter;
  final List<DictEntry> effects;
  final List<DictEntry> tags;
  final List<DictEntry> bingji;
  final List<String> orderedEffectCats;
  final String locusTab;
  final bool showMeridian;
  final bool showMoreTags;
  final bool showGuideDetail;
  final ValueChanged<String> onLocusTab;
  final VoidCallback onToggleMeridian;
  final VoidCallback onToggleMoreTags;
  final VoidCallback onToggleGuideDetail;
  final ValueChanged<void Function(HerbFilter)> onChanged;
  final VoidCallback onClear;

  List<DictEntry> _entriesOf(String cat) => effects.where((e) => e.cat == cat).toList();

  List<String> _tagsOfCat(String cat) => uniqueStrings(tags.where((t) => t.cat == cat).map((t) => t.label));

  @override
  Widget build(BuildContext context) {
    final hasAny = filter.hasAnyCondition;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(color: AppColors.inkMist, borderRadius: BorderRadius.circular(9)),
              child: const Icon(Icons.tune_rounded, size: 16, color: AppColors.ink),
            ),
            const SizedBox(width: 9),
            Expanded(child: Text('筛选条件', style: serifStyle(size: 18, height: 1.3))),
            if (hasAny)
              TextButton(
                onPressed: onClear,
                style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5)),
                child: const Text('清空', style: TextStyle(fontSize: 12)),
              ),
          ],
        ),
        const SizedBox(height: 5),
        Text('同一组内任一命中；不同组之间同时满足。点击已选条件可取消。', style: sansStyle(size: 11.5, color: AppColors.textMuted, height: 1.55)),
        const SizedBox(height: 10),
        const SoftDivider(),
        _sectionTitle('功效', '先选大类，也可精确到功效短语'),
        Wrap(
          spacing: 7,
          runSpacing: 7,
          children: [
            for (final c in orderedEffectCats)
              FilterPill(
                label: c,
                dense: true,
                accent: effectAccent(c),
                selected: filter.isEffectCatActive(c, effects),
                onTap: () => onChanged((f) => f.toggleEffectCat(c, effects)),
              ),
          ],
        ),
        for (final c in orderedEffectCats)
          if (filter.isEffectCatActive(c, effects)) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              constraints: const BoxConstraints(maxHeight: 188),
              padding: const EdgeInsets.fromLTRB(10, 9, 10, 10),
              decoration: BoxDecoration(color: AppColors.paper, borderRadius: BorderRadius.circular(11)),
              child: SingleChildScrollView(
                primary: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('精确到$c功效短语 · ${_entriesOf(c).length} 项（可上下滚动）',
                        style: sansStyle(size: 11, weight: FontWeight.w600, color: AppColors.textMuted)),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final e in _entriesOf(c))
                          FilterPill(
                            label: e.label,
                            dense: true,
                            accent: effectAccent(e.cat),
                            selected: filter.effectCodes.contains(e.code),
                            tooltip: '示例库中 ${e.usage} 条证据',
                            onTap: () => onChanged((f) => f.toggleEffectCode(e.code, e.cat)),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        _sectionDivider(),
        _sectionTitle('作用定位', '按脏腑、经脉、三焦等分别查'),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final sys in kLocusSystemOrder)
              FilterPill(
                label: kLocusSystemLabels[sys]!,
                dense: true,
                selected: locusTab == sys,
                accent: AppColors.ink,
                trailing: (filter.loci[sys]?.isNotEmpty ?? false)
                    ? Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                        decoration: BoxDecoration(
                          color: locusTab == sys ? AppColors.paperLight.withValues(alpha: 0.2) : AppColors.inkMist,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text('${filter.loci[sys]!.length}',
                            style: sansStyle(size: 10.5, weight: FontWeight.w600, color: locusTab == sys ? AppColors.paperLight : AppColors.ink)),
                      )
                    : null,
                onTap: () => onLocusTab(sys),
              ),
          ],
        ),
        const SizedBox(height: 10),
        if (locusTab == 'jingluo')
          Padding(
            padding: const EdgeInsets.only(bottom: 7),
            child: Row(
              children: [
                Text('显示为', style: sansStyle(size: 11.5, color: AppColors.textMuted)),
                const SizedBox(width: 8),
                FilterPill(label: '脏腑', dense: true, selected: !showMeridian, onTap: onToggleMeridian, accent: AppColors.inkSoft),
                const SizedBox(width: 5),
                FilterPill(
                  label: '经脉全称',
                  dense: true,
                  selected: showMeridian,
                  onTap: onToggleMeridian,
                  accent: AppColors.inkSoft,
                  tooltip: '脏腑与经脉共用同一套 jingluo 坐标，只存一份，仅切换显示粒度',
                ),
              ],
            ),
          ),
        Wrap(
          spacing: 7,
          runSpacing: 7,
          children: [
            for (final code in kLocusCodes[locusTab] ?? const <String>[])
              FilterPill(
                label: locusTab == 'jingluo' && showMeridian ? (kMeridianByOrgan[code] ?? code) : code,
                dense: true,
                selected: filter.loci[locusTab]?.contains(code) ?? false,
                accent: AppColors.ink,
                onTap: () => onChanged((f) => f.toggleLocus(locusTab, code)),
              ),
          ],
        ),
        if ((filter.loci[locusTab]?.length ?? 0) >= 2) ...[
          const SizedBox(height: 8),
          FilterPill(
            label: filter.locusAll.contains(locusTab) ? '所选各项须同时命中' : '默认任一命中，改为全部同时命中',
            dense: true,
            selected: filter.locusAll.contains(locusTab),
            accent: AppColors.inkSoft,
            leading: filter.locusAll.contains(locusTab) ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded,
            onTap: () => onChanged((f) => f.toggleLocusAll(locusTab)),
          ),
        ],
        const SizedBox(height: 7),
        Text(
          locusTab == 'jingluo'
              ? '“归肺经”是定位；能否“把药力带到肺”要看引导关系。'
              : locusTab == 'sanjiao'
                  ? '示例库不预置三焦归属（三焦须独立辨证录入，不能由归经反推）；可到药材档案补录，或用“辨证取药”按三焦对应脏腑筛选。'
                  : '这些坐标与归经相互独立，同选时取交集。',
          style: sansStyle(size: 11, color: AppColors.textFaint, height: 1.55),
        ),
        _sectionDivider(),
        _sectionTitle('药性', '四气、五味、走守、燥润各自成组'),
        for (final cat in kCoreTagCategories)
          _tagGroup(cat, context),
        if (showMoreTags)
          for (final cat in kMoreTagCategories)
            if (tags.any((t) => t.cat == cat)) _tagGroup(cat, context),
        const SizedBox(height: 4),
        InkWell(
          onTap: onToggleMoreTags,
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 2),
            child: Row(
              children: [
                Icon(showMoreTags ? Icons.expand_less_rounded : Icons.expand_more_rounded, size: 17, color: AppColors.inkSoft),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(showMoreTags ? '收起更多药性' : '更多药性：刚柔、动静、缓急、力、轻重…',
                      style: sansStyle(size: 12, weight: FontWeight.w500, color: AppColors.inkSoft, height: 1.5)),
                ),
              ],
            ),
          ),
        ),
        if (showMoreTags) ...[
          const SizedBox(height: 4),
          Text('灰显项表示示例库暂未录入对应药材，可在药材详情中补充；录入后即可参与组合检索。',
              style: sansStyle(size: 11, color: AppColors.textFaint, height: 1.55)),
        ],
        _sectionDivider(),
        _sectionTitle('病机', '以病机查候选用药，再按三焦收窄'),
        for (final cat in uniqueStrings(bingji.map((b) => b.cat)))
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 24,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(cat, style: sansStyle(size: 11.5, weight: FontWeight.w700, color: AppColors.blue)),
                  ),
                ),
                Expanded(
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final b in bingji.where((b) => b.cat == cat))
                        FilterPill(
                          label: b.label,
                          dense: true,
                          accent: AppColors.blue,
                          selected: filter.bingjiCodes.contains(b.code),
                          tooltip: '示例库中 ${b.usage} 条药材关联',
                          onTap: () => onChanged((f) => f.toggleBingji(b.code)),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        _sectionDivider(),
        _sectionTitle('引导关系', '引经、使药、药引独立录入，不由归经推导'),
        Wrap(
          spacing: 7,
          runSpacing: 7,
          children: [
            for (final e in kGuideRoleLabels.entries)
              FilterPill(
                label: e.value,
                dense: true,
                accent: AppColors.cinnabar,
                selected: filter.guideRoles.contains(e.key),
                onTap: () => onChanged((f) => f.toggleGuideRole(e.key)),
              ),
          ],
        ),
        const SizedBox(height: 6),
        InkWell(
          onTap: onToggleGuideDetail,
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 2),
            child: Row(
              children: [
                Icon(showGuideDetail ? Icons.expand_less_rounded : Icons.expand_more_rounded, size: 17, color: AppColors.inkSoft),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    showGuideDetail ? '收起去向与方向' : '指定去向 / 方位（如“引药至肺”）',
                    style: sansStyle(size: 12, weight: FontWeight.w500, color: AppColors.inkSoft, height: 1.5),
                  ),
                ),
                if (filter.guideTargets.isNotEmpty || filter.guideDirs.isNotEmpty)
                  Text('${filter.guideTargets.length + filter.guideDirs.length} 已选',
                      style: sansStyle(size: 11, weight: FontWeight.w600, color: AppColors.cinnabar)),
              ],
            ),
          ),
        ),
        if (showGuideDetail) ...[
          const SizedBox(height: 4),
          Text('目标脏腑', style: sansStyle(size: 11.5, weight: FontWeight.w600, color: AppColors.textMuted)),
          const SizedBox(height: 5),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final organ in kLocusCodes['jingluo']!)
                FilterPill(
                  label: organ,
                  dense: true,
                  accent: AppColors.cinnabar,
                  selected: filter.guideTargets.contains(organ),
                  onTap: () => onChanged((f) => f.toggleGuideTarget(organ)),
                ),
            ],
          ),
          const SizedBox(height: 9),
          Text('方向 / 趋向', style: sansStyle(size: 11.5, weight: FontWeight.w600, color: AppColors.textMuted)),
          const SizedBox(height: 5),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final e in kGuideDirLabels.entries)
                FilterPill(
                  label: e.value,
                  dense: true,
                  accent: AppColors.cinnabar,
                  selected: filter.guideDirs.contains(e.key),
                  onTap: () => onChanged((f) => f.toggleGuideDir(e.key)),
                ),
            ],
          ),
          const SizedBox(height: 8),
          FilterPill(
            label: '计入方向型引药（上行 / 下行）',
            dense: true,
            accent: AppColors.jade,
            selected: filter.includeDirectionalGuides,
            leading: filter.includeDirectionalGuides ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded,
            tooltip: '选择上焦心肺目标时把“载药上行”也算入；选择肾、膀胱、大肠、小肠目标时把“引药下行”也算入。',
            onTap: () => onChanged((f) => f.includeDirectionalGuides = !f.includeDirectionalGuides),
          ),
          const SizedBox(height: 7),
          Text('例如：引经报使 + 目标肺，会看到桔梗；方向型记录与归经靶向分开存储，不把 target 与归经绑死。',
              style: sansStyle(size: 11, color: AppColors.textFaint, height: 1.55)),
        ],
      ],
    );
  }

  Widget _tagGroup(String cat, BuildContext context) {
    final labels = _tagsOfCat(cat);
    if (labels.isEmpty) return const SizedBox.shrink();
    final entries = tags.where((t) => t.cat == cat).toList();
    final selectedCount = filter.tags[cat]?.length ?? 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(tagCategoryLabel(cat), style: sansStyle(size: 11.5, weight: FontWeight.w600, color: AppColors.textMuted)),
              if (selectedCount > 0) ...[
                const SizedBox(width: 6),
                Text('已选 $selectedCount', style: sansStyle(size: 10.5, color: tagAccent(cat), weight: FontWeight.w600)),
              ],
            ],
          ),
          const SizedBox(height: 5),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final t in entries)
                FilterPill(
                  label: t.label,
                  dense: true,
                  accent: tagAccent(cat),
                  selected: filter.tags[cat]?.contains(t.code) ?? false,
                  muted: t.usage == 0,
                  tooltip: t.usage == 0 ? '示例库暂无该标签的药材记录' : '示例库中 ${t.usage} 条药性记录',
                  onTap: t.usage == 0 ? null : () => onChanged((f) => f.toggleTag(cat, t.code)),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String title, String hint) {
    return Padding(
      padding: const EdgeInsets.only(top: 13, bottom: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Text(title, style: serifStyle(size: 16.5, height: 1.35)),
          const SizedBox(width: 8),
          Expanded(child: Text(hint, style: sansStyle(size: 11, color: AppColors.textFaint, height: 1.5))),
        ],
      ),
    );
  }

  Widget _sectionDivider() => const Padding(
        padding: EdgeInsets.only(top: 6),
        child: SoftDivider(),
      );
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.herb, required this.filter, required this.effectLabelsByCode, required this.onTap});

  final HerbData herb;
  final HerbFilter filter;
  final Map<String, String> effectLabelsByCode;
  final VoidCallback onTap;

  bool _effectMatches(EffectLink e) => filter.effectCodes.contains(e.code) || filter.effectCats.contains(e.cat);

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 600;
    final effects = herb.distinctEffects;
    final maxEffects = compact ? 4 : 5;
    final shown = effects.take(maxEffects).toList();
    final aliases = herb.aliases.take(3).join('、');
    return PaperCard(
      onTap: onTap,
      padding: EdgeInsets.all(compact ? 16 : 19),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 5,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(herb.nameCn, style: serifStyle(size: compact ? 21 : 23, height: 1.3)),
                        if (herb.isVariant) VariantBadge(herb: herb, fontSize: 10.5),
                        if (herb.latin != null)
                          Text(herb.latin!, maxLines: 1, overflow: TextOverflow.ellipsis,
                              style: sansStyle(size: 11.5, color: AppColors.textMuted, height: 1.4).copyWith(fontStyle: FontStyle.italic)),
                      ],
                    ),
                    if (aliases.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text('又名 $aliases${herb.aliases.length > 3 ? ' 等' : ''}', style: sansStyle(size: 11.5, color: AppColors.textFaint, height: 1.5)),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (herb.hasGuide)
                Tooltip(
                  message: herb.ownGuides.map((g) => '${g.roleLabel}：${g.destination}').toSet().join('\n'),
                  child: const TagBadge(
                    label: '有引导记载',
                    icon: Icons.alt_route_rounded,
                    background: AppColors.cinnabarSoft,
                    foreground: AppColors.cinnabarDark,
                    fontSize: 11,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final v in herb.qiLabels) _natureBadge(v, '气'),
              for (final v in herb.weiLabels) _natureBadge(v, '味'),
              for (final v in herb.duLabels)
                TagBadge(
                  label: v,
                  background: v == '无毒' ? AppColors.jadeSoft : AppColors.dangerSoft,
                  foreground: v == '无毒' ? AppColors.jade : AppColors.danger,
                  fontSize: 11.5,
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                ),
              if (herb.organs.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(color: AppColors.inkMist, borderRadius: BorderRadius.circular(7)),
                  child: Text('归 ${herb.organs.take(6).join(' · ')}${herb.organs.length > 6 ? ' …' : ''}',
                      style: sansStyle(size: 11.5, weight: FontWeight.w600, color: AppColors.ink, height: 1.35)),
                ),
              if (herb.sanjiao.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(color: AppColors.paperDark, borderRadius: BorderRadius.circular(7)),
                  child: Text(herb.sanjiao.join(' · '), style: sansStyle(size: 11.5, weight: FontWeight.w500, color: AppColors.textSoft, height: 1.35)),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: [
              for (final e in shown) _EffectBadge(effect: e, highlighted: _effectMatches(e)),
              if (effects.length > maxEffects)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
                  child: Text('+${effects.length - maxEffects}', style: sansStyle(size: 12, weight: FontWeight.w600, color: AppColors.textMuted)),
                ),
            ],
          ),
          if (herb.indicationRaw != null && herb.indicationRaw!.isNotEmpty) ...[
            const SizedBox(height: 11),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: Text('主治', style: sansStyle(size: 11.5, weight: FontWeight.w700, color: AppColors.textMuted, height: 1.6)),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    herb.indicationRaw!,
                    maxLines: compact ? 2 : 2,
                    overflow: TextOverflow.ellipsis,
                    style: sansStyle(size: 12.3, color: AppColors.textSoft, height: 1.65),
                  ),
                ),
              ],
            ),
          ],
          if (herb.bingji.isNotEmpty) ...[
            const SizedBox(height: 9),
            Wrap(
              spacing: 6,
              runSpacing: 5,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text('病机', style: sansStyle(size: 11.5, weight: FontWeight.w700, color: AppColors.textMuted)),
                for (final b in herb.distinctBingji.take(5))
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                      color: filter.bingjiCodes.contains(b.code) ? AppColors.blue.withValues(alpha: 0.15) : AppColors.paper,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: filter.bingjiCodes.contains(b.code) ? AppColors.blue.withValues(alpha: 0.4) : AppColors.lineSoft),
                    ),
                    child: Text('${b.label} ${levelDots(b.lv)}', style: sansStyle(size: 11, color: filter.bingjiCodes.contains(b.code) ? AppColors.blue : AppColors.textMuted, height: 1.35)),
                  ),
                if (herb.distinctBingji.length > 5)
                  Text('+${herb.distinctBingji.length - 5}', style: sansStyle(size: 11, color: AppColors.textFaint)),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _natureBadge(String label, String kind) {
    final bool warm = const {'温', '热'}.contains(label);
    final bool cool = const {'寒', '凉'}.contains(label);
    final Color bg;
    final Color fg;
    if (kind == '气') {
      bg = warm ? AppColors.cinnabarSoft : (cool ? AppColors.blueSoft : AppColors.paperDark);
      fg = warm ? AppColors.cinnabarDark : (cool ? AppColors.blue : AppColors.textSoft);
    } else {
      bg = AppColors.amberSoft;
      fg = AppColors.amber;
    }
    return TagBadge(label: label, background: bg, foreground: fg, fontSize: 11.5, padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4));
  }
}

class _EffectBadge extends StatelessWidget {
  const _EffectBadge({required this.effect, required this.highlighted});

  final EffectLink effect;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final accent = effectAccent(effect.cat);
    return Tooltip(
      message: '${effect.cat} · ${effect.label} · ${levelLabel(effect.lv)}${effect.procName == null ? '' : ' · ${effect.procName}'}${effect.refTitle == null ? '' : ' · ${effect.refTitle}'}',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: highlighted ? accent.withValues(alpha: 0.11) : AppColors.paper,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: highlighted ? accent.withValues(alpha: 0.42) : AppColors.lineSoft, width: highlighted ? 1.15 : 1),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(effect.label, style: sansStyle(size: 12.5, weight: highlighted ? FontWeight.w600 : FontWeight.w500, color: AppColors.text, height: 1.35)),
            const SizedBox(width: 7),
            LevelDots(lv: effect.lv, showLabel: false, size: 6, gap: 2.5),
          ],
        ),
      ),
    );
  }
}
