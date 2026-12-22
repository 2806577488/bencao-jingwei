import 'package:material_ui/material_ui.dart';

import '../../app_state.dart';
import '../../data/catalog.dart';
import '../../data/compat_logic.dart';
import '../../data/models.dart';
import '../palette.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/herb_picker_dialog.dart';
import 'herb_detail_page.dart';

class _CompatPreset {
  const _CompatPreset({
    required this.key,
    required this.title,
    required this.summary,
    required this.description,
    required this.icon,
    required this.accent,
    this.labels = const {},
  });

  final String key;
  final String title;
  final String summary;
  final String description;
  final IconData icon;
  final Color accent;
  final Map<String, Set<String>> labels;
}

const _presets = <_CompatPreset>[
  _CompatPreset(
    key: 'warm_dry',
    title: '温燥',
    summary: '温 / 热  +  燥',
    description: '你常用的反佐入口：先找温燥，再与主药归经取交集。',
    icon: Icons.wb_sunny_outlined,
    accent: AppColors.cinnabar,
    labels: {'qi': {'温', '热'}, 'zaorun': {'燥'}},
  ),
  _CompatPreset(
    key: 'warm',
    title: '温热',
    summary: '温 / 热（不要求燥）',
    description: '同经温燥药不足时自动放宽的方向：只要温热即可。',
    icon: Icons.local_fire_department_outlined,
    accent: AppColors.cinnabarDark,
    labels: {'qi': {'温', '热'}},
  ),
  _CompatPreset(
    key: 'cold',
    title: '寒凉',
    summary: '寒 / 凉',
    description: '偏寒凉药性的一条线索，适合与温热主药对照。',
    icon: Icons.ac_unit_rounded,
    accent: AppColors.blue,
    labels: {'qi': {'寒', '凉'}},
  ),
  _CompatPreset(
    key: 'sweet_moist',
    title: '甘润',
    summary: '甘  +  润',
    description: '甘味而润，偏柔润的候选方向。',
    icon: Icons.water_drop_outlined,
    accent: AppColors.amber,
    labels: {'wei': {'甘'}, 'zaorun': {'润'}},
  ),
  _CompatPreset(
    key: 'pungent_moving',
    title: '辛散走窜',
    summary: '辛  +  走而不守 / 能走能守',
    description: '把“辛味”和“走性”分开作为两个条件；走窜不等于能引经。',
    icon: Icons.air_rounded,
    accent: AppColors.jade,
    labels: {'wei': {'辛'}, 'zoushou': {'走而不守', '能走能守'}},
  ),
  _CompatPreset(
    key: 'custom',
    title: '自定义药性',
    summary: '自由选择标签',
    description: '自己组合药性：同一维度任一命中，不同维度取交集。',
    icon: Icons.tune_rounded,
    accent: AppColors.inkSoft,
  ),
];

class CompatibilityPage extends StatefulWidget {
  const CompatibilityPage({super.key});

  @override
  State<CompatibilityPage> createState() => _CompatibilityPageState();
}

class _CompatibilityPageState extends State<CompatibilityPage> {
  List<HerbData> _allHerbs = [];
  List<DictEntry> _tagDict = [];
  HerbData? _principal;
  AutoCompatSuggestion? _autoSuggestion;
  bool _manualMode = false;
  bool _showManualControls = false;
  final ScrollController _resultsScroll = ScrollController();
  String _presetKey = 'warm_dry';
  final Map<String, Set<String>> _customTags = {};
  Set<String> _targetMeridians = {};
  List<HerbData> _results = [];
  List<String> _excluded = [];
  String _mode = 'candidates';
  bool _ready = false;
  bool _searching = false;
  String? _error;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _resultsScroll.dispose();
    super.dispose();
  }

  void _applyAutoSuggestion(HerbData herb) {
    final suggestion = autoCompatSuggestion(herb);
    _autoSuggestion = suggestion;
    _manualMode = false;
    _showManualControls = false;
    _presetKey = suggestion.primaryPresetKey;
    _targetMeridians = {...herb.organs};
    _customTags.clear();
  }

  bool get _autoFallbackUsed {
    final auto = _autoSuggestion;
    return !_manualMode &&
        auto != null &&
        auto.oppositeInferred &&
        _targetMeridians.isNotEmpty &&
        _presetKey != auto.primaryPresetKey;
  }

  void _scrollResultsTop() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _resultsScroll.hasClients) _resultsScroll.jumpTo(0);
    });
  }

  Future<void> _load() async {
    try {
      final herbsFuture = appState.repo.allHerbs();
      final tagsFuture = appState.repo.tagDict();
      final herbs = await herbsFuture;
      final tags = await tagsFuture;
      if (!mounted) return;
      final id = appState.compatPrincipalId;
      HerbData? principal;
      if (id != null) {
        for (final h in herbs) {
          if (h.id == id) {
            principal = h;
            break;
          }
        }
      }
      setState(() {
        _allHerbs = herbs;
        _tagDict = tags;
        _principal = principal;
        if (principal != null) _applyAutoSuggestion(principal);
        _ready = true;
        _error = null;
      });
      if (principal != null) await _runSearch();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _ready = true;
      });
    }
  }

  Map<String, Set<String>> _tagCodesForPreset(String key) {
    if (key == 'custom') {
      return {
      for (final e in _customTags.entries)
        if (e.value.isNotEmpty) e.key: {...e.value},
      };
    }
    final preset = _presets.firstWhere((p) => p.key == key, orElse: () => _presets.first);
    final out = <String, Set<String>>{};
    for (final entry in preset.labels.entries) {
      final codes = <String>{
        for (final t in _tagDict)
          if (t.cat == entry.key && entry.value.contains(t.label)) t.code,
      };
      if (codes.isNotEmpty) out[entry.key] = codes;
    }
    return out;
  }

  Map<String, Set<String>> _selectedTagCodes() => _tagCodesForPreset(_presetKey);

  Future<void> _runSearch() async {
    final principal = _principal;
    final gen = ++_generation;
    if (principal == null) {
      setState(() {
        _results = [];
        _excluded = [];
        _searching = false;
      });
      return;
    }
    final auto = !_manualMode && _autoSuggestion != null;
    final tryKeys = auto ? _autoSuggestion!.tryPresetKeys : <String>[_presetKey];
    final meridians = {..._targetMeridians};
    setState(() {
      _searching = true;
      _error = null;
    });
    try {
      CompatMatches? chosen;
      var usedKey = tryKeys.last;
      for (final key in tryKeys) {
        final matches = await appState.repo.compatCandidates(
          principal: principal,
          tagCodes: _tagCodesForPreset(key),
          targetMeridians: meridians,
        );
        if (!mounted || gen != _generation) return;
        chosen = matches;
        usedKey = key;
        if (matches.items.isNotEmpty) break;
      }
      if (!mounted || gen != _generation || chosen == null) return;
      setState(() {
        _presetKey = usedKey;
        _results = chosen!.items;
        _excluded = chosen.excludedByContraindication;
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

  void _choosePrincipal(HerbData? herb) {
    if (herb == null) return;
    appState.compatPrincipalId = herb.id;
    setState(() {
      _principal = herb;
      _mode = 'candidates';
      _applyAutoSuggestion(herb);
    });
    _runSearch();
    _scrollResultsTop();
  }

  void _choosePreset(String key) {
    if (_presetKey == key && _manualMode) return;
    setState(() {
      _presetKey = key;
      _manualMode = true;
    });
    _runSearch();
  }

  void _toggleTargetMeridian(String code) {
    setState(() {
      _manualMode = true;
      if (!_targetMeridians.add(code)) _targetMeridians.remove(code);
    });
    _runSearch();
  }

  void _toggleCustomTag(String cat, String code) {
    setState(() {
      _manualMode = true;
      final set = _customTags.putIfAbsent(cat, () => <String>{});
      if (!set.add(code)) set.remove(code);
    });
    _runSearch();
  }

  void _toggleManualControls() {
    setState(() {
      _showManualControls = !_showManualControls;
      if (_showManualControls) _manualMode = true;
    });
  }

  void _restoreAuto() {
    final herb = _principal;
    if (herb == null) return;
    setState(() {
      _applyAutoSuggestion(herb);
      _mode = 'candidates';
    });
    _runSearch();
    _scrollResultsTop();
  }

  void _openHerb(int id) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => HerbDetailPage(herbId: id)));
  }

  String _currentPresetTitle() {
    if (_presetKey == 'custom') return '自定义药性';
    return _presets.firstWhere((p) => p.key == _presetKey, orElse: () => _presets.first).title;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (!_ready) return const LoadingPane(message: '正在准备反佐分析…');
        if (_error != null && _allHerbs.isEmpty) return ErrorPane(message: _error!, onRetry: _load);
        final wide = constraints.maxWidth >= 1040;
        if (_principal == null) return _buildEmptyPrincipal(context);
        final pad = pagePadding(context);
        final setup = PaperCard(
          padding: EdgeInsets.zero,
          child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(19, 18, 19, 22), child: _buildSetupPanel()),
        );
        if (wide) {
          return Padding(
            padding: EdgeInsets.fromLTRB(pad.left, 32, pad.right, 26),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildHeader(),
                const SizedBox(height: 20),
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(width: 408, child: setup),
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
          padding: pad,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildHeader(),
              const SizedBox(height: 16),
              setup,
              const SizedBox(height: 18),
              _buildResultsPane(scrollable: false),
            ],
          ),
        );
      },
    );
  }

  Widget _buildHeader() {
    return const PageHeader(
      kicker: '反佐参考 · PAIRING LENS',
      title: '选主药，系统直接告诉你可用什么反佐',
      subtitle: '系统读取主药的寒热药性与归经，自动给出反佐方向，按“共同归经数 → 功效权重”排好参考候选，并避开有相反 / 十九畏记载的药材。',
    );
  }

  Widget _buildEmptyPrincipal(BuildContext context) {
    return SingleChildScrollView(
      padding: pagePadding(context),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 960),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildHeader(),
              const SizedBox(height: 22),
              PaperCard(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const SealMark(size: 42, char: '佐', color: AppColors.inkSoft),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('先选择一味主药', style: serifStyle(size: 21, height: 1.35)),
                              const SizedBox(height: 3),
                              Text('选好后，系统会自动判断反佐方向并排出同经参考，不需要你先选模板；有需要再展开手动调整。', style: sansStyle(size: 12.5, color: AppColors.textMuted, height: 1.6)),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    _principalDropdown(),
                    const SizedBox(height: 16),
                    const InfoNote(
                      text: '本页是检索与配伍思路辅助，不是处方生成器。候选是否适用，须结合主药与患者的寒热虚实、证候、炮制、剂量与禁忌综合判断。',
                      color: AppColors.amberSoft,
                      iconColor: AppColors.amber,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _principalDropdown() {
    final herb = _principal;
    final enabled = _allHerbs.isNotEmpty;
    return Material(
      color: AppColors.paperLight,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: enabled ? _pickPrincipal : null,
        child: InputDecorator(
          decoration: const InputDecoration(
            labelText: '选择主药（按药名搜索）',
            hintText: '例如：黄芩、茯苓、萆薢',
            suffixIcon: Icon(Icons.search_rounded, size: 20, color: AppColors.textMuted),
          ),
          child: Text(
            herb?.nameCn ?? (enabled ? '点击搜索 ${_allHerbs.length} 味药材' : '正在加载药库…'),
            style: sansStyle(size: 13.5, color: herb == null ? AppColors.textFaint : AppColors.text, height: 1.4),
          ),
        ),
      ),
    );
  }

  Future<void> _pickPrincipal() async {
    final chosen = await showDialog<HerbData>(
      context: context,
      builder: (_) => HerbPickerDialog(
        herbs: _allHerbs,
        title: '选一味主药',
        hintText: '搜药名、别名或拉丁名…',
      ),
    );
    if (chosen == null || !mounted) return;
    _choosePrincipal(chosen);
  }

  Widget _stepHeader(String letter, String title, String subtitle) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 27,
          height: 27,
          alignment: Alignment.center,
          decoration: const BoxDecoration(color: AppColors.inkMist, shape: BoxShape.circle),
          child: Text(letter, style: serifStyle(size: 13, color: AppColors.ink, height: 1.1)),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: serifStyle(size: 17, height: 1.4)),
              const SizedBox(height: 2),
              Text(subtitle, style: sansStyle(size: 11.8, color: AppColors.textMuted, height: 1.55)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPrincipalSummary(HerbData herb) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: AppColors.paper, borderRadius: BorderRadius.circular(13)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SealMark(size: 40, char: herb.nameCn.characters.first, color: AppColors.ink),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(child: Text(herb.nameCn, style: serifStyle(size: 19, height: 1.35))),
                    const SizedBox(width: 8),
                    if (herb.isVariant) VariantBadge(herb: herb, fontSize: 10.3),
                    if (herb.hasGuide)
                      const TagBadge(label: '有引导记载', background: AppColors.cinnabarSoft, foreground: AppColors.cinnabarDark, fontSize: 10.5, padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2)),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  [...herb.qiLabels, ...herb.weiLabels, ...herb.duLabels, if (herb.organs.isNotEmpty) '归${herb.organs.join('、')}经'].join(' · '),
                  style: sansStyle(size: 12, color: AppColors.textMuted, height: 1.6),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 5,
                  children: [
                    for (final e in herb.distinctEffects.take(4))
                      TagBadge(label: e.label, background: effectAccent(e.cat).withValues(alpha: 0.10), foreground: effectAccent(e.cat), fontSize: 11, padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3)),
                  ],
                ),
                const SizedBox(height: 5),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text('${herb.distinctEffects.length} 个功效词条', style: sansStyle(size: 11, color: AppColors.textFaint)),
                    TextButton(
                      onPressed: () => _openHerb(herb.id),
                      style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0), minimumSize: const Size(0, 24), tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                      child: const Text('查看主药档案 →', style: TextStyle(fontSize: 11.5)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAutoVerdictCard(HerbData herb) {
    final auto = _autoSuggestion;
    final selectedOrgans = herb.organs.where(_targetMeridians.contains).toList();
    if (_manualMode) {
      return Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: AppColors.goldSoft.withValues(alpha: 0.65),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.gold.withValues(alpha: 0.25)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(padding: EdgeInsets.only(top: 1), child: Icon(Icons.tune_rounded, size: 17, color: AppColors.amber)),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('当前为手动条件', style: serifStyle(size: 16, height: 1.4)),
                  const SizedBox(height: 3),
                  Text(
                    '${_currentPresetTitle()} + 共同归经（${selectedOrgans.isEmpty ? '未选择' : selectedOrgans.join('、')}）。这是你设定的筛选，不是系统自动判断。',
                    style: sansStyle(size: 11.8, color: AppColors.textSoft, height: 1.65),
                  ),
                  TextButton.icon(
                    onPressed: _restoreAuto,
                    style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2), minimumSize: const Size(0, 28)),
                    icon: const Icon(Icons.auto_awesome_rounded, size: 15),
                    label: const Text('恢复系统建议', style: TextStyle(fontSize: 12)),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }
    if (auto == null) return const SizedBox.shrink();
    final neutral = auto.kind == CompatAutoKind.neutral;
    final fallback = _autoFallbackUsed;
    final String title;
    final String body;
    if (neutral) {
      final nature = [...herb.qiLabels, ...herb.weiLabels].join('、');
      title = '$nature · 寒热偏性不明显';
      body = '系统不能按寒热相反推出反佐方向。下面沿用「${_currentPresetTitle()}」+ 共同归经，仅作为同经参考，不代表它们是寒热相反的反佐药。';
    } else if (auto.kind == CompatAutoKind.coldMain) {
      title = '主药偏寒凉 → 反佐取「${_currentPresetTitle()}」';
      body = fallback
          ? '同经温燥候选不足，系统已自动放宽为「温热」（不要求燥）；仍要求与主药有共同归经，并排除相反 / 十九畏。'
          : '系统从温 / 热而燥的药里找与主药同归经的药；归经取交集，再排除相反 / 十九畏。';
    } else {
      title = '主药偏温热 → 反佐取「寒凉」';
      body = '系统从寒 / 凉的药里找与主药同归经的药；归经取交集，再排除相反 / 十九畏。';
    }
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: neutral ? AppColors.amberSoft.withValues(alpha: 0.68) : AppColors.inkMist.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: (neutral ? AppColors.amber : AppColors.ink).withValues(alpha: 0.18)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(neutral ? Icons.info_outline_rounded : Icons.auto_awesome_rounded, size: 17, color: neutral ? AppColors.amber : AppColors.ink),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: serifStyle(size: 16, height: 1.45)),
                const SizedBox(height: 4),
                Text(body, style: sansStyle(size: 11.8, color: AppColors.textSoft, height: 1.65)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSetupPanel() {
    final herb = _principal!;
    final customSelectedCount = _customTags.values.fold<int>(0, (n, s) => n + s.length);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _stepHeader('A', '主药', '只选主药即可；系统会自动判断反佐方向并排出同经参考。'),
        const SizedBox(height: 10),
        _principalDropdown(),
        const SizedBox(height: 12),
        _buildPrincipalSummary(herb),
        const SizedBox(height: 15),
        const SoftDivider(),
        const SizedBox(height: 14),
        _stepHeader('结果', '系统判断', '由主药四气推出相反方向，再结合归经与药对禁忌。'),
        const SizedBox(height: 10),
        _buildAutoVerdictCard(herb),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: Text(
                _showManualControls ? '手动调整（修改后不再自动）' : '对结果不满意？可以自己换方向、放宽归经。',
                style: sansStyle(size: 11.8, color: AppColors.textMuted, height: 1.5),
              ),
            ),
            TextButton.icon(
              onPressed: _toggleManualControls,
              style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4)),
              icon: Icon(_showManualControls ? Icons.expand_less_rounded : Icons.tune_rounded, size: 16),
              label: Text(_showManualControls ? '收起手动调整' : '手动调整条件', style: const TextStyle(fontSize: 12.3)),
            ),
          ],
        ),
        if (_showManualControls) ...[
          if (_manualMode)
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    const TagBadge(label: '手动条件', background: AppColors.goldSoft, foreground: AppColors.amber, fontSize: 10.5, padding: EdgeInsets.symmetric(horizontal: 7, vertical: 2)),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: _restoreAuto,
                      style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2), minimumSize: const Size(0, 28)),
                      icon: const Icon(Icons.auto_awesome_rounded, size: 14),
                      label: const Text('恢复系统建议', style: TextStyle(fontSize: 11.8)),
                    ),
                  ],
                ),
              ),
            ),
          _stepHeader('B', '反佐药性模板', '系统已自动选过一次；这里只用于换成你的思路。'),
          const SizedBox(height: 10),
          for (final p in _presets) ...[
            _PresetOption(
              preset: p,
              selected: _presetKey == p.key,
              detail: p.key == 'custom' && p.key == _presetKey && customSelectedCount > 0 ? '已选 $customSelectedCount 个药性标签' : null,
              onTap: () => _choosePreset(p.key),
            ),
            const SizedBox(height: 7),
          ],
          if (_presetKey == 'custom') ...[
            const SizedBox(height: 4),
            for (final cat in kTagCategoryOrder)
              if (_tagDict.any((t) => t.cat == cat && t.usage > 0)) ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 58,
                        child: Padding(
                          padding: const EdgeInsets.only(top: 5),
                          child: Text(tagCategoryLabel(cat), style: sansStyle(size: 11.8, weight: FontWeight.w600, color: AppColors.textMuted)),
                        ),
                      ),
                      Expanded(
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final t in _tagDict.where((t) => t.cat == cat && t.usage > 0))
                              FilterPill(
                                label: t.label,
                                dense: true,
                                accent: tagAccent(cat),
                                selected: _customTags[cat]?.contains(t.code) ?? false,
                                onTap: () => _toggleCustomTag(cat, t.code),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            Text('同类别内多选取任一；不同类别之间须同时满足。', style: sansStyle(size: 11, color: AppColors.textFaint, height: 1.55)),
          ] else ...[
            const SizedBox(height: 3),
            Text('当前模板要求：${_presetTitleDescription()}', style: sansStyle(size: 11.3, color: AppColors.textFaint, height: 1.55)),
          ],
          const SizedBox(height: 13),
          const SoftDivider(),
          const SizedBox(height: 13),
          _stepHeader('C', '共同归经', '默认取主药全部归经；只勾选想作为“交集”的那些经。两药归经有交集即可，不要求完全相同。'),
          const SizedBox(height: 11),
          if (herb.organs.isEmpty)
            const InfoNote(
              text: '主药尚未录入归经，暂时无法按“共同归经”寻找反佐候选。请先到主药档案补充作用定位。',
              color: AppColors.amberSoft,
              iconColor: AppColors.amber,
            )
          else ...[
            Wrap(
              spacing: 7,
              runSpacing: 7,
              children: [
                for (final o in herb.organs)
                  FilterPill(
                    label: '$o · ${kMeridianByOrgan[o] ?? o}',
                    dense: true,
                    accent: AppColors.ink,
                    selected: _targetMeridians.contains(o),
                    onTap: () => _toggleTargetMeridian(o),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    _targetMeridians.isEmpty ? '至少勾选一个归经才能找同经候选。' : '当前要求：与主药在 ${herb.organs.where(_targetMeridians.contains).join('、')} 上相交。',
                    style: sansStyle(size: 11.3, color: _targetMeridians.isEmpty ? AppColors.danger : AppColors.textFaint, height: 1.55),
                  ),
                ),
                if (_targetMeridians.length != herb.organs.length)
                  TextButton(
                    onPressed: () {
                      setState(() {
                        _manualMode = true;
                        _targetMeridians = {...herb.organs};
                      });
                      _runSearch();
                    },
                    style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2)),
                    child: const Text('恢复全部', style: TextStyle(fontSize: 11.5)),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          const InfoNote(
            text: '“归经相同”按交集非空处理。反佐模板只负责指定要找的药性方向；是否适合作为反佐，仍要结合证候与方义判断。',
            color: AppColors.jadeSoft,
            iconColor: AppColors.jade,
            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          ),
        ],
        const SizedBox(height: 12),
        _actionsPreview(0),
      ],
    );
  }

  String _presetTitleDescription() {
    final p = _presets.firstWhere((p) => p.key == _presetKey, orElse: () => _presets.first);
    return p.summary;
  }

  Widget _actionsPreview(int categoryCount) {
    if (_principal!.relations.any((r) => r.isContraindicated)) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(padding: EdgeInsets.only(top: 1), child: Icon(Icons.gpp_maybe_outlined, size: 16, color: AppColors.danger)),
          const SizedBox(width: 7),
          Expanded(
            child: Text('主药已有相反 / 十九畏记载，候选会自动排除相应用药。请在右侧“药对关系”查看，并核对完整禁忌资料。',
                style: sansStyle(size: 11.5, color: AppColors.danger, height: 1.6)),
          ),
        ],
      );
    }
    return const SizedBox.shrink();
  }

  Widget _buildAnswerCard(HerbData herb, Map<String, Set<String>> selectedCodes, int matchedCount, bool hasShared) {
    final auto = _autoSuggestion;
    final isAuto = !_manualMode && auto != null;
    final neutralRef = isAuto && auto.kind == CompatAutoKind.neutral;
    final accent = neutralRef ? AppColors.amber : (isAuto ? AppColors.ink : AppColors.inkSoft);
    final background = neutralRef
        ? AppColors.amberSoft.withValues(alpha: 0.62)
        : (isAuto ? AppColors.inkMist.withValues(alpha: 0.62) : AppColors.paperLight);
    final selectedOrgans = herb.organs.where(_targetMeridians.contains).toList();
    final qiText = herb.qiLabels.isEmpty ? '四气未录入' : herb.qiLabels.join('、');
    final effectiveTitle = _currentPresetTitle();
    final String title;
    final String lead;
    if (isAuto) {
      if (neutralRef) {
        final nature = [...herb.qiLabels, ...herb.weiLabels].join('、');
        title = '${herb.nameCn}（${nature.isEmpty ? '性味未录入' : nature}）：寒热偏性不明显';
        lead = '系统不能按寒热相反推出反佐方向。下面沿用「$effectiveTitle」+ 共同归经${selectedOrgans.isEmpty ? '' : '（${selectedOrgans.join('、')}）'}，仅作为同经参考，不代表它们是寒热相反的反佐药。';
      } else if (auto.kind == CompatAutoKind.coldMain) {
        title = '系统判断：${herb.nameCn}（$qiText）→ 反佐取「$effectiveTitle」';
        lead = _autoFallbackUsed
            ? '主药偏寒凉；同经温燥候选不足，已自动放宽为「温热」（不要求燥），仍要求与主药有共同归经${selectedOrgans.isEmpty ? '' : '（${selectedOrgans.join('、')}）'}。'
            : '主药偏寒凉，所以反佐方向取温热而燥；候选还须与主药有共同归经${selectedOrgans.isEmpty ? '' : '（${selectedOrgans.join('、')}）'}，并自动排除相反 / 十九畏。';
      } else {
        title = '系统判断：${herb.nameCn}（$qiText）→ 反佐取「$effectiveTitle」';
        lead = '主药偏温热，所以反佐方向取寒凉；候选还须与主药有共同归经${selectedOrgans.isEmpty ? '' : '（${selectedOrgans.join('、')}）'}，并自动排除相反 / 十九畏。';
      }
    } else {
      title = '手动条件：$effectiveTitle';
      lead = '共同归经${selectedOrgans.isEmpty ? '未选择' : '（${selectedOrgans.join('、')}）'}。这是你设定的筛选结果，不是系统自动判断。';
    }
    final picks = _results.take(3).toList();
    final hasDirection = hasShared && matchedCount > 0;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 15, 16, 16),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: accent.withValues(alpha: 0.22)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SealMark(size: 38, char: neutralRef ? '参' : '佐', color: accent),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: serifStyle(size: 20, height: 1.4)),
                    const SizedBox(height: 4),
                    Text(lead, style: sansStyle(size: 12.3, color: AppColors.textSoft, height: 1.7)),
                  ],
                ),
              ),
            ],
          ),
          if (hasShared) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 7,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                TagBadge(label: '主药 $qiText', background: AppColors.paperLight.withValues(alpha: 0.8), foreground: AppColors.textSoft, fontSize: 11.5, padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4)),
                Icon(Icons.arrow_forward_rounded, size: 14, color: AppColors.textFaint),
                TagBadge(label: neutralRef ? '参考方向 $effectiveTitle' : '反佐方向 $effectiveTitle', background: accent.withValues(alpha: 0.12), foreground: accent, fontSize: 12, padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4)),
                Icon(Icons.arrow_forward_rounded, size: 14, color: AppColors.textFaint),
                TagBadge(label: '同经 ${selectedOrgans.join('、')}', background: AppColors.paperLight.withValues(alpha: 0.8), foreground: AppColors.ink, fontSize: 11.5, padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4)),
              ],
            ),
          ],
          if (hasDirection && picks.isNotEmpty) ...[
            const SizedBox(height: 13),
            Text(
              neutralRef ? '同经参考 · 先看这几味' : (_manualMode ? '当前条件候选 · 先看这几味' : '可用反佐参考 · 先看这几味'),
              style: sansStyle(size: 11.5, weight: FontWeight.w600, color: AppColors.textMuted, height: 1.5),
            ),
            const SizedBox(height: 7),
            Wrap(
              spacing: 8,
              runSpacing: 7,
              children: [
                for (var i = 0; i < picks.length; i++)
                  _TopPickChip(
                    rank: i + 1,
                    herb: picks[i],
                    sharedCount: sharedTargetMeridians(herb, picks[i], _targetMeridians).length,
                    accent: accent,
                    onTap: () => _openHerb(picks[i].id),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text('共 ${_results.length} 味，全部候选在下方。排序只按“共同归经数 → 功效总权重”，是检索契合度，不代表临床主次。', style: sansStyle(size: 11, color: AppColors.textFaint, height: 1.55)),
          ],
          if (!isAuto)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _restoreAuto,
                style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2), minimumSize: const Size(0, 30)),
                icon: const Icon(Icons.auto_awesome_rounded, size: 15),
                label: const Text('恢复系统建议', style: TextStyle(fontSize: 12)),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildResultsPane({required bool scrollable}) {
    final herb = _principal!;
    final relationCount = herb.relations.length;
    final hasShared = _targetMeridians.isNotEmpty;
    final selectedCodes = _selectedTagCodes();
    final matchedCount = selectedCodes.values.fold<int>(0, (n, s) => n + s.length);
    final auto = _autoSuggestion;
    final neutralRef = !_manualMode && auto != null && auto.kind == CompatAutoKind.neutral;
    final hasSelection = hasShared && matchedCount > 0;
    final topTitle = neutralRef ? '同经温燥参考' : (_manualMode ? '同经反佐候选' : '可用反佐参考');
    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            FilterPill(label: '反佐候选 ${hasSelection ? _results.length : ''}'.trim(), accent: AppColors.ink, selected: _mode == 'candidates', onTap: () => setState(() => _mode = 'candidates')),
            FilterPill(label: '药对关系 ${relationCount > 0 ? relationCount : ''}'.trim(), accent: AppColors.cinnabar, selected: _mode == 'relations', onTap: () => setState(() => _mode = 'relations')),
          ],
        ),
        const SizedBox(height: 12),
        if (_mode == 'candidates') ...[
          _buildAnswerCard(herb, selectedCodes, matchedCount, hasShared),
          const SizedBox(height: 10),
          const InfoNote(
            text: '以上是按药性与共同归经得到的参考，不是处方。寒热相反、同经、权重高都不等于一定适合此人此证；请结合证候、炮制、剂量与配伍禁忌判断。',
            icon: Icons.fact_check_outlined,
            color: AppColors.amberSoft,
            iconColor: AppColors.amber,
            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          ),
          if (_excluded.isNotEmpty) ...[
            const SizedBox(height: 9),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(color: AppColors.dangerSoft, borderRadius: BorderRadius.circular(11)),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(padding: EdgeInsets.only(top: 1), child: Icon(Icons.gpp_maybe_outlined, size: 16, color: AppColors.danger)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text('已避开与主药有相反 / 十九畏记载的药材：${_excluded.join('、')}。示例库禁忌清单不完整，请另行核对。', style: sansStyle(size: 12, color: AppColors.danger, height: 1.6)),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: AnimatedOpacity(
              opacity: _searching ? 1 : 0,
              duration: const Duration(milliseconds: 160),
              child: const LinearProgressIndicator(minHeight: 2.2, color: AppColors.gold, backgroundColor: AppColors.lineSoft),
            ),
          ),
          if (hasSelection) ...[
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(topTitle, style: serifStyle(size: 22, height: 1.3)),
                const SizedBox(width: 9),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 2),
                    child: Text(_searching ? '正在整理…' : '共 ${_results.length} 味 · 已按契合度排序', style: sansStyle(size: 12, color: AppColors.textMuted, height: 1.5)),
                  ),
                ),
              ],
            ),
          ],
        ],
      ],
    );
    final Widget body;
    if (_mode == 'relations') {
      body = _buildRelationsBody(herb, scrollable: scrollable);
    } else if (_error != null) {
      body = ErrorPane(message: _error!, onRetry: _runSearch, title: '反佐候选加载失败');
    } else if (!hasShared) {
      body = EmptyPane(
        icon: Icons.alt_route_rounded,
        title: '需要至少一个共同归经',
        message: '主药尚未录入归经，或者共同归经被全部取消。归经是找同经反佐的必要条件；请先补充归经或恢复系统建议。',
        action: OutlinedButton.icon(onPressed: _restoreAuto, icon: const Icon(Icons.auto_awesome_rounded, size: 17), label: const Text('恢复系统建议')),
      );
    } else if (matchedCount == 0) {
      body = EmptyPane(
        icon: Icons.tune_rounded,
        title: '当前手动条件还没有药性方向',
        message: '自定义药性时请至少勾选一个标签；或者恢复系统建议，让系统按主药四气决定方向。',
        action: OutlinedButton.icon(onPressed: _restoreAuto, icon: const Icon(Icons.auto_awesome_rounded, size: 17), label: const Text('恢复系统建议')),
      );
    } else if (_searching && _results.isEmpty) {
      body = const LoadingPane(message: '正在整理系统建议…');
    } else if (_results.isEmpty) {
      body = EmptyPane(
        icon: Icons.filter_alt_off_outlined,
        title: neutralRef ? '同经没有找到可作参考的温燥药' : '同经没有找到这一反佐方向的候选',
        message: neutralRef
            ? '主药寒热偏性不明显，示例库对燥润、走守等扩展药性录入也有限。可以手动换一个方向或放宽归经，但不要据此认定“没有药可用”。'
            : '系统已按相反药性 + 共同归经筛选，并排除了有相反 / 十九畏记载的药。可以手动放宽归经或换方向；示例库未找到不等于临床不存在。',
        action: _manualMode
            ? OutlinedButton.icon(onPressed: _restoreAuto, icon: const Icon(Icons.auto_awesome_rounded, size: 17), label: const Text('恢复系统建议'))
            : OutlinedButton.icon(onPressed: _toggleManualControls, icon: const Icon(Icons.tune_rounded, size: 17), label: const Text('手动换方向 / 放宽归经')),
      );
    } else {
      final List<Widget> cards = [];
      for (var i = 0; i < _results.length; i++) {
        if (i > 0) cards.add(const SizedBox(height: 11));
        cards.add(_CompatCandidateCard(
          rank: i + 1,
          herb: _results[i],
          selectedTagCodes: selectedCodes,
          sharedOrgans: sharedTargetMeridians(herb, _results[i], _targetMeridians),
          onTap: () => _openHerb(_results[i].id),
        ));
      }
      body = scrollable
          ? ListView.separated(
              controller: _resultsScroll,
              padding: const EdgeInsets.only(bottom: 18),
              itemCount: _results.length,
              separatorBuilder: (_, _) => const SizedBox(height: 11),
              itemBuilder: (_, i) => _CompatCandidateCard(
                rank: i + 1,
                herb: _results[i],
                selectedTagCodes: selectedCodes,
                sharedOrgans: sharedTargetMeridians(herb, _results[i], _targetMeridians),
                onTap: () => _openHerb(_results[i].id),
              ),
            )
          : Column(children: cards);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        if (_mode == 'candidates' && (hasSelection || _searching)) const SizedBox(height: 8),
        if (scrollable) Expanded(child: body) else body,
      ],
    );
  }

  Widget _buildRelationsBody(HerbData herb, {required bool scrollable}) {
    final relations = herb.relations;
    if (relations.isEmpty) {
      return EmptyPane(
        icon: Icons.link_off_rounded,
        title: '示例库没有「${herb.nameCn}」的直接药对记载',
        message: '空白只表示本库尚未收录，不代表没有配伍关系。你可以在药材详情里添加相须、相使、相恶、相反等关系与出处。',
      );
    }
    Widget cardFor(RelationLink r) {
        final otherId = r.otherId(herb.id);
        final otherName = r.otherName(herb.id);
        return PaperCard(
          onTap: () => _openHerb(otherId),
          padding: const EdgeInsets.all(16),
          color: r.isContraindicated ? AppColors.dangerSoft.withValues(alpha: 0.5) : AppColors.paperLight,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  TagBadge(
                    label: r.relLabel,
                    background: r.isContraindicated ? AppColors.danger : AppColors.jade,
                    foreground: AppColors.paperLight,
                    fontSize: 11.5,
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text('${r.aName}  →  ${r.bName}', style: sansStyle(size: 14.5, weight: FontWeight.w600, color: AppColors.text, height: 1.5)),
                  ),
                  const Icon(Icons.chevron_right_rounded, size: 18, color: AppColors.textFaint),
                ],
              ),
              const SizedBox(height: 7),
              Text(
                r.isContraindicated
                    ? '与主药 ${herb.nameCn} 存在配伍禁忌记载；按当前模板符合条件的「$otherName」会被自动排除。示例库清单不完整，请核对权威资料。'
                    : '与 ${herb.nameCn} 有“${kRelShortLabels[r.rel] ?? r.rel}”记载。药对关系是关系数据，不等于单味药的性味归经。',
                style: sansStyle(size: 12.3, color: AppColors.textSoft, height: 1.65),
              ),
              if (r.quote != null && r.quote!.isNotEmpty) ...[
                const SizedBox(height: 5),
                Text('“${r.quote}”', style: sansStyle(size: 12, color: AppColors.textMuted, height: 1.6)),
              ],
              if (r.refTitle != null) ...[
                const SizedBox(height: 3),
                Text(r.refTitle!, style: sansStyle(size: 11.2, color: AppColors.textFaint)),
              ],
            ],
          ),
        );
    }
    if (scrollable) {
      return ListView.separated(
        padding: const EdgeInsets.only(top: 8, bottom: 18),
        itemCount: relations.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, i) => cardFor(relations[i]),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 18),
      child: Column(
        children: [
          for (var i = 0; i < relations.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            cardFor(relations[i]),
          ],
        ],
      ),
    );
  }
}

class _PresetOption extends StatelessWidget {
  const _PresetOption({required this.preset, required this.selected, required this.onTap, this.detail});
  final _CompatPreset preset;
  final bool selected;
  final VoidCallback onTap;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(13),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.fromLTRB(11, 9, 10, 9),
          decoration: BoxDecoration(
            color: selected ? preset.accent.withValues(alpha: 0.09) : AppColors.paper,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: selected ? preset.accent.withValues(alpha: 0.65) : AppColors.lineSoft, width: selected ? 1.3 : 1),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(color: selected ? preset.accent : preset.accent.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(9)),
                child: Icon(preset.icon, size: 17, color: selected ? AppColors.paperLight : preset.accent),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(child: Text(preset.title, style: sansStyle(size: 13.8, weight: FontWeight.w600, color: selected ? preset.accent : AppColors.text, height: 1.4))),
                        if (selected) Icon(Icons.check_circle_rounded, size: 17, color: preset.accent),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(detail ?? preset.summary, style: sansStyle(size: 11.5, weight: FontWeight.w500, color: selected ? preset.accent : AppColors.textMuted, height: 1.5)),
                    const SizedBox(height: 2),
                    Text(preset.description, style: sansStyle(size: 11.2, color: AppColors.textFaint, height: 1.55)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TopPickChip extends StatelessWidget {
  const _TopPickChip({
    required this.rank,
    required this.herb,
    required this.sharedCount,
    required this.accent,
    required this.onTap,
  });

  final int rank;
  final HerbData herb;
  final int sharedCount;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.paperLight.withValues(alpha: 0.92),
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(8, 7, 11, 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: accent.withValues(alpha: 0.24)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 24,
                height: 24,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
                child: Text('$rank', style: serifStyle(size: 12, color: AppColors.paperLight, height: 1.1)),
              ),
              const SizedBox(width: 7),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(herb.nameCn, style: serifStyle(size: 16, height: 1.25)),
                  const SizedBox(height: 1),
                  Text('同归 $sharedCount 经', style: sansStyle(size: 10.3, color: AppColors.textMuted, height: 1.35)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CompatCandidateCard extends StatelessWidget {
  const _CompatCandidateCard({
    required this.rank,
    required this.herb,
    required this.selectedTagCodes,
    required this.sharedOrgans,
    required this.onTap,
  });

  final int rank;
  final HerbData herb;
  final Map<String, Set<String>> selectedTagCodes;
  final List<String> sharedOrgans;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final matched = <TagLink>[];
    final seen = <String>{};
    for (final t in herb.ownTags) {
      final selected = selectedTagCodes[t.cat]?.contains(t.code) ?? false;
      if (!selected) continue;
      final key = '${t.cat}|${t.label}|${t.procName ?? ''}';
      if (seen.add(key)) matched.add(t);
    }
    final effects = herb.distinctEffects.take(4).toList();
    return PaperCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(17, 15, 15, 15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: rank <= 3 ? AppColors.ink : AppColors.paper,
                  shape: BoxShape.circle,
                  border: Border.all(color: rank <= 3 ? AppColors.ink : AppColors.line),
                ),
                child: Text('$rank', style: serifStyle(size: 13, color: rank <= 3 ? AppColors.paperLight : AppColors.textMuted, height: 1.1)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(herb.nameCn, style: serifStyle(size: 21, height: 1.35)),
                        if (herb.isVariant) VariantBadge(herb: herb, fontSize: 10.5),
                        if (herb.hasGuide)
                          const TagBadge(label: '有引导记载', icon: Icons.alt_route_rounded, background: AppColors.cinnabarSoft, foreground: AppColors.cinnabarDark, fontSize: 10.5, padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2)),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Wrap(
                      spacing: 6,
                      runSpacing: 5,
                      children: [
                        for (final o in sharedOrgans)
                          TagBadge(label: '同归 $o 经', icon: Icons.hub_outlined, background: AppColors.inkMist, foreground: AppColors.ink, fontSize: 11, padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3)),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              const Padding(padding: EdgeInsets.only(top: 4), child: Icon(Icons.chevron_right_rounded, size: 19, color: AppColors.textFaint)),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final t in matched)
                TagBadge(
                  label: t.procName == null ? t.label : '${t.label} · ${t.procName}',
                  background: tagAccent(t.cat).withValues(alpha: 0.12),
                  foreground: tagAccent(t.cat),
                  icon: Icons.check_rounded,
                  fontSize: 11.8,
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                ),
              if (matched.isEmpty)
                Text('符合所选药性模板', style: sansStyle(size: 11.8, color: AppColors.textMuted)),
              Text('· 归 ${herb.organs.join('、')}经', style: sansStyle(size: 11.8, color: AppColors.textMuted, height: 1.6)),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final e in effects)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(color: AppColors.paper, borderRadius: BorderRadius.circular(7), border: Border.all(color: AppColors.lineSoft)),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(e.label, style: sansStyle(size: 12, color: AppColors.text, weight: FontWeight.w500, height: 1.35)),
                      if (e.lv > 0) ...[
                        const SizedBox(width: 5),
                        LevelDots(lv: e.lv, showLabel: false, size: 5.5, gap: 2),
                      ],
                    ],
                  ),
                ),
              if (herb.distinctEffects.length > effects.length)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Text('+${herb.distinctEffects.length - effects.length}', style: sansStyle(size: 11.5, color: AppColors.textFaint)),
                ),
            ],
          ),
          if (herb.indicationRaw != null && herb.indicationRaw!.isNotEmpty) ...[
            const SizedBox(height: 9),
            Text('主治：${herb.indicationRaw!}', maxLines: 2, overflow: TextOverflow.ellipsis, style: sansStyle(size: 12, color: AppColors.textMuted, height: 1.65)),
          ],
        ],
      ),
    );
  }
}
