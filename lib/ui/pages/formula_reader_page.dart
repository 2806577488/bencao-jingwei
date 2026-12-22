import 'package:material_ui/material_ui.dart';

import '../../app_state.dart';
import '../../data/formula_lineage.dart';
import '../../data/models.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/formula_widgets.dart';
import 'herb_detail_page.dart';

String _mainCategory(FormulaData f) {
  final raw = f.category?.trim() ?? '';
  if (raw.isEmpty) return '未分类';
  return raw.split('·').first.trim();
}

/// "方剂谱系" reading block: curated source-backed derivation edges plus
/// purely structural matches computed from the normalized herb families.
class FormulaLineageSection extends StatelessWidget {
  const FormulaLineageSection({super.key, required this.formula, required this.lineage, this.onOpenFormula});

  final FormulaData formula;
  final FormulaLineage lineage;
  final ValueChanged<int>? onOpenFormula;

  @override
  Widget build(BuildContext context) {
    final curated = lineage.entries.where((e) => e.curated).toList()
      ..sort((a, b) {
        if (a.otherIsBase != b.otherIsBase) return a.otherIsBase ? -1 : 1;
        return 0;
      });
    final inferred = lineage.entries.where((e) => !e.curated).toList();
    final isEmpty = curated.isEmpty && inferred.isEmpty && lineage.declaredBaseName == null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(width: 3.5, height: 17, decoration: BoxDecoration(color: AppColors.plum, borderRadius: BorderRadius.circular(2))),
              const SizedBox(width: 8),
              const Icon(Icons.account_tree_outlined, size: 16, color: AppColors.plum),
              const SizedBox(width: 6),
              Text('方剂谱系 · 派生关系', style: serifStyle(size: 18, height: 1.35)),
            ],
          ),
          const SizedBox(height: 7),
          Text(
            '「资料谱系」是有方书/教材/公开来源依据的加减、合方或现代改制；「组成自动识别」只把同组炮制品/品种归一为同一基原后比较药味集合，不等于历史源流考证，也不代表两方可以互换。点相关方可直接读方。',
            style: sansStyle(size: 11.5, color: AppColors.textMuted, height: 1.62),
          ),
          if (lineage.declaredBaseName != null) ...[
            const SizedBox(height: 9),
            _declaredBaseBanner(lineage),
          ],
          if (isEmpty) ...[
            const SizedBox(height: 9),
            Text('暂未收录或识别到与这首方组成相近的派生关系；「我的方」的加减如果改动较大，也可能不会命中自动识别。',
                style: sansStyle(size: 11.8, color: AppColors.textFaint, height: 1.6)),
          ],
          if (curated.isNotEmpty) ...[
            _groupTitle('资料所载的渊源 / 化裁（可点击读方）'),
            for (final e in curated) _row(e),
          ],
          if (inferred.isNotEmpty) ...[
            _groupTitle('组成自动识别（仅按药味集合计算，仅供参考）'),
            for (final e in inferred) _row(e),
          ],
        ],
      ),
    );
  }

  Widget _groupTitle(String text) {
    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 5),
      child: Text(text, style: sansStyle(size: 11.8, weight: FontWeight.w700, color: AppColors.textMuted, height: 1.5)),
    );
  }

  Widget _declaredBaseBanner(FormulaLineage l) {
    return Container(
      padding: const EdgeInsets.fromLTRB(11, 9, 8, 9),
      decoration: BoxDecoration(color: AppColors.goldSoft.withValues(alpha: 0.7), borderRadius: BorderRadius.circular(11)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 7,
            runSpacing: 3,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Icon(Icons.link_rounded, size: 16, color: AppColors.amber),
              Text('来源底方：${l.declaredBaseName}', style: sansStyle(size: 13, weight: FontWeight.w600, color: AppColors.text, height: 1.55)),
              if (l.declaredBaseId != null && onOpenFormula != null)
                TextButton(
                  onPressed: () => onOpenFormula!(l.declaredBaseId!),
                  style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0), minimumSize: const Size(0, 26), tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                  child: const Text('读底方 →', style: TextStyle(fontSize: 11.5)),
                ),
            ],
          ),
          const SizedBox(height: 3),
          Text('从底方到本方的组成变化：${l.declaredBaseChanges ?? '组成相同（炮制规格或剂量/角色可能不同）'}',
              style: sansStyle(size: 12, color: AppColors.textSoft, height: 1.6)),
        ],
      ),
    );
  }

  Widget _row(FormulaLineageEntry e) {
    final clickable = onOpenFormula != null;
    final accent = e.curated ? AppColors.plum : AppColors.inkSoft;
    final showChanges = e.curated && e.changes != null && (e.note == null || !e.note!.contains(e.changes!));
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Material(
        color: AppColors.paper,
        borderRadius: BorderRadius.circular(11),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: clickable ? () => onOpenFormula!(e.otherId) : null,
          child: Container(
            padding: const EdgeInsets.fromLTRB(11, 9, 8, 9),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(11), border: Border.all(color: AppColors.lineSoft)),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 7,
                        runSpacing: 3,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(e.otherName, style: serifStyle(size: 16.2, height: 1.3)),
                          TagBadge(
                            label: e.relationLabel,
                            background: accent.withValues(alpha: 0.11),
                            foreground: accent,
                            fontSize: 10,
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          ),
                          Text(
                            e.curated ? (e.otherIsBase ? '本方所自出' : '由本方派生出') : '仅按组成比较 · 非源流断定',
                            style: sansStyle(size: 10.8, color: AppColors.textFaint, height: 1.4),
                          ),
                        ],
                      ),
                      if (e.note != null && e.note!.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(e.note!, style: sansStyle(size: 11.8, color: AppColors.textSoft, height: 1.6)),
                      ],
                      if (showChanges) ...[
                        const SizedBox(height: 2),
                        Text('组成差异（自动计算）：${e.changes}', style: sansStyle(size: 11.3, color: AppColors.textMuted, height: 1.55)),
                      ],
                      if (e.curated && e.source != null && e.source!.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text('依据：${e.source}', style: sansStyle(size: 10.9, color: AppColors.textFaint, height: 1.55)),
                      ],
                    ],
                  ),
                ),
                if (clickable)
                  const Padding(padding: EdgeInsets.only(top: 4, left: 4), child: Icon(Icons.chevron_right_rounded, size: 18, color: AppColors.textFaint)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class FormulaReaderPage extends StatefulWidget {
  const FormulaReaderPage({super.key});

  @override
  State<FormulaReaderPage> createState() => _FormulaReaderPageState();
}

class _FormulaReaderPageState extends State<FormulaReaderPage> {
  final TextEditingController _search = TextEditingController();
  List<FormulaData> _formulas = [];
  List<FormulaDerivation> _derivations = [];
  FormulaHerbFamilyIndex? _familyIndex;
  bool _loading = true;
  String? _error;
  String _query = '';
  String _category = '全部';
  int? _selectedId;

  @override
  void initState() {
    super.initState();
    _selectedId = appState.readerFormulaId;
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await appState.repo.listFormulas();
      final derivations = await appState.repo.formulaDerivations();
      final herbs = await appState.repo.allHerbs();
      if (!mounted) return;
      final wanted = appState.readerFormulaId ?? _selectedId;
      var selected = wanted;
      if (selected == null || !list.any((f) => f.id == selected)) {
        selected = list.isEmpty ? null : list.first.id;
      }
      setState(() {
        _formulas = list;
        _derivations = derivations;
        _familyIndex = FormulaHerbFamilyIndex.fromHerbs(herbs);
        _selectedId = selected;
        _loading = false;
      });
      appState.readerFormulaId = selected;
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  List<String> get _categories {
    final seen = <String>{};
    return ['全部', for (final f in _formulas) if (seen.add(_mainCategory(f))) _mainCategory(f)];
  }

  List<FormulaData> get _filtered {
    final q = _query.trim().toLowerCase();
    return _formulas.where((f) {
      if (_category != '全部' && _mainCategory(f) != _category) return false;
      if (q.isEmpty) return true;
      final haystack = [
        f.name,
        f.alias ?? '',
        f.source ?? '',
        f.category ?? '',
        f.functionText ?? '',
        f.indicationText ?? '',
        ...f.items.map((e) => e.herbName),
      ].join(' ').toLowerCase();
      return haystack.contains(q);
    }).toList();
  }

  void _normalizeSelection() {
    final visible = _filtered;
    if (_selectedId == null || !visible.any((f) => f.id == _selectedId)) {
      _selectedId = visible.isEmpty ? null : visible.first.id;
      appState.readerFormulaId = _selectedId;
    }
  }

  void _select(int id) {
    setState(() => _selectedId = id);
    appState.readerFormulaId = id;
  }

  void _openRelatedFormula(int id) {
    if (!_formulas.any((f) => f.id == id)) return;
    if (!_filtered.any((f) => f.id == id)) {
      _search.clear();
      _query = '';
      _category = '全部';
    }
    _select(id);
  }

  FormulaLineage? _lineageFor(FormulaData f) {
    final familyIndex = _familyIndex;
    if (familyIndex == null) return null;
    return buildFormulaLineage(
      subject: f,
      allFormulas: _formulas,
      curatedEdges: _derivations,
      familyIndex: familyIndex,
    );
  }

  void _useFormula(FormulaData f) {
    appState.openComposerWithDraft(FormulaDraft.fromFormula(f, editing: false));
  }

  void _editFormula(FormulaData f) {
    appState.openComposerWithDraft(FormulaDraft.fromFormula(f, editing: true));
  }

  Future<void> _deleteFormula(FormulaData f) async {
    final ok = await showConfirmDialog(
      context,
      title: '删除「${f.name}」？',
      message: '这会从「我的方」中删除已保存的配药草稿，操作不可恢复。内置底方不受影响。',
      confirmLabel: '删除',
      danger: true,
    );
    if (!ok || !mounted) return;
    try {
      await appState.repo.deleteFormula(f.id);
      if (!mounted) return;
      showSnack(context, '已删除自拟方「${f.name}」');
      appState.readerFormulaId = null;
      appState.bumpData();
    } catch (error) {
      if (mounted) showSnack(context, error.toString(), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final desktop = MediaQuery.sizeOf(context).width >= 1180;
    if (_loading && _formulas.isEmpty) {
      return Padding(
        padding: pagePadding(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _header(context),
            const Expanded(child: LoadingPane(message: '正在展开方剂库…')),
          ],
        ),
      );
    }
    if (_error != null && _formulas.isEmpty) {
      return Padding(
        padding: pagePadding(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _header(context),
            Expanded(child: ErrorPane(title: '方剂库加载失败', message: _error!, onRetry: _load)),
          ],
        ),
      );
    }
    if (desktop) return _buildDesktop(context);
    return _buildCompact(context);
  }

  Widget _header(BuildContext context) {
    return PageHeader(
      kicker: '读方 · FORMULA READER',
      title: '读方：先读懂原方，再动手加减',
      subtitle:
          '${_formulas.isEmpty ? '内置常用底方' : '内置 ${_formulas.length} 首常用底方'}（含经典常用方与现代研制方）：读组成与君臣佐使、功用主治、方解、加减变化和使用注意。点组成里的药材可读完整药性；「方剂谱系」列明资料所载派生关系并按组成识别相近类方（含你的自拟方）。',
      action: OutlinedButton.icon(
        onPressed: () => appState.navigate(AppSection.composer),
        icon: const Icon(Icons.edit_note_rounded, size: 19),
        label: const Text('打开配药台'),
      ),
    );
  }

  Widget _filters() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _search,
          onChanged: (v) => setState(() {
            _query = v;
            _normalizeSelection();
          }),
          style: sansStyle(size: 13.5),
          decoration: InputDecoration(
            hintText: '搜方名、出处、组成或功用…',
            prefixIcon: const Icon(Icons.search_rounded, size: 20, color: AppColors.textMuted),
            suffixIcon: _query.isEmpty
                ? null
                : IconButton(
                    tooltip: '清空',
                    onPressed: () {
                      _search.clear();
                      setState(() {
                        _query = '';
                        _normalizeSelection();
                      });
                    },
                    icon: const Icon(Icons.close_rounded, size: 18),
                  ),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final c in _categories)
              FilterPill(
                label: c,
                dense: true,
                accent: AppColors.ink,
                selected: _category == c,
                onTap: () => setState(() {
                  _category = c;
                  _normalizeSelection();
                }),
              ),
          ],
        ),
      ],
    );
  }

  Widget _listCard(FormulaData f, {required VoidCallback onTap}) {
    final selected = f.id == _selectedId;
    final qiNames = f.items.map((e) => e.herbName).join('、');
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: PaperCard(
        onTap: onTap,
        padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
        radius: 15,
        color: selected ? AppColors.inkMist.withValues(alpha: 0.65) : AppColors.paperLight,
        borderColor: selected ? AppColors.ink.withValues(alpha: 0.36) : AppColors.lineSoft,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(child: Text(f.name, style: serifStyle(size: 19, height: 1.35), maxLines: 1, overflow: TextOverflow.ellipsis)),
                if (!f.isBuiltin)
                  const Padding(
                    padding: EdgeInsets.only(left: 6),
                    child: TagBadge(label: '我的方', background: AppColors.goldSoft, foreground: AppColors.amber, fontSize: 10, padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2)),
                  ),
                if (selected) const Icon(Icons.chevron_right_rounded, size: 19, color: AppColors.inkSoft),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              [if (f.source != null && f.source!.isNotEmpty) f.source!, if (f.category != null && f.category!.isNotEmpty) f.category!].join(' · '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: sansStyle(size: 11.5, color: AppColors.textMuted, height: 1.5),
            ),
            if (f.functionText != null && f.functionText!.isNotEmpty) ...[
              const SizedBox(height: 5),
              Text(f.functionText!, maxLines: 2, overflow: TextOverflow.ellipsis, style: sansStyle(size: 12.8, color: AppColors.textSoft, height: 1.55)),
            ],
            const SizedBox(height: 5),
            Text('${f.items.length} 味 · $qiNames', maxLines: 2, overflow: TextOverflow.ellipsis, style: sansStyle(size: 11.3, color: AppColors.textMuted, height: 1.55)),
          ],
        ),
      ),
    );
  }

  Widget _buildDesktop(BuildContext context) {
    final visible = _filtered;
    final matches = visible.where((f) => f.id == _selectedId).toList();
    final selected = matches.isEmpty ? null : matches.first;
    return Padding(
      padding: pagePadding(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _header(context),
          const SizedBox(height: 20),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 336,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _filters(),
                      const SizedBox(height: 10),
                      Text('${visible.length} 首方 · 点击读方', style: sansStyle(size: 11.8, color: AppColors.textFaint, height: 1.5)),
                      const SizedBox(height: 8),
                      Expanded(
                        child: visible.isEmpty
                            ? const EmptyPane(icon: Icons.menu_book_outlined, title: '没有找到这首方', message: '换一个关键词，或者切回“全部”分类。')
                            : ListView(
                                padding: const EdgeInsets.only(bottom: 20),
                                children: [
                                  for (final f in visible) _listCard(f, onTap: () => _select(f.id)),
                                ],
                              ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 20),
                Expanded(
                  child: PaperCard(
                    padding: EdgeInsets.zero,
                    child: selected == null
                        ? const EmptyPane(icon: Icons.menu_book_outlined, title: '读一首方', message: '左侧选一首底方，开始读它的组成、方解与加减。')
                        : SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(26, 24, 26, 28),
                            child: FormulaDetailBody(
                              formula: selected,
                              lineage: _lineageFor(selected),
                              onOpenFormula: _openRelatedFormula,
                              onUse: () => _useFormula(selected),
                              onEdit: selected.isBuiltin ? null : () => _editFormula(selected),
                              onDelete: selected.isBuiltin ? null : () => _deleteFormula(selected),
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompact(BuildContext context) {
    final visible = _filtered;
    return SingleChildScrollView(
      padding: pagePadding(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _header(context),
          const SizedBox(height: 18),
          _filters(),
          const SizedBox(height: 10),
          Text('${visible.length} 首方 · 点击打开读方', style: sansStyle(size: 11.8, color: AppColors.textFaint)),
          const SizedBox(height: 8),
          if (visible.isEmpty)
            const EmptyPane(icon: Icons.menu_book_outlined, title: '没有找到这首方', message: '换一个关键词，或者切回“全部”分类。')
          else
            for (final f in visible)
              _listCard(
                f,
                onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => FormulaDetailScreen(formulaId: f.id))),
              ),
          const SizedBox(height: 8),
          const InfoNote(
            text: '方剂数据为示例整理，供学习方义与组方思路；不替代医生辨证与处方。方中参考用量须结合个体、炮制与煎服法核对。',
            icon: Icons.info_outline_rounded,
          ),
        ],
      ),
    );
  }
}

/// Mobile / tablet pushed reading screen.
class FormulaDetailScreen extends StatefulWidget {
  const FormulaDetailScreen({super.key, required this.formulaId});
  final int formulaId;

  @override
  State<FormulaDetailScreen> createState() => _FormulaDetailScreenState();
}

class _FormulaDetailScreenState extends State<FormulaDetailScreen> {
  FormulaData? _formula;
  FormulaLineage? _lineage;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final f = await appState.repo.getFormula(widget.formulaId);
      final allFormulas = await appState.repo.listFormulas();
      final derivations = await appState.repo.formulaDerivations();
      final herbs = await appState.repo.allHerbs();
      final familyIndex = FormulaHerbFamilyIndex.fromHerbs(herbs);
      if (!mounted) return;
      setState(() {
        _formula = f;
        _lineage = f == null
            ? null
            : buildFormulaLineage(
                subject: f,
                allFormulas: allFormulas,
                curatedEdges: derivations,
                familyIndex: familyIndex,
              );
        _loading = false;
        if (f == null) _error = '这首方已不存在';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  void _use() {
    final f = _formula;
    if (f == null) return;
    appState.openComposerWithDraft(FormulaDraft.fromFormula(f, editing: false));
    Navigator.of(context).popUntil((r) => r.isFirst);
  }

  void _edit() {
    final f = _formula;
    if (f == null || f.isBuiltin) return;
    appState.openComposerWithDraft(FormulaDraft.fromFormula(f, editing: true));
    Navigator.of(context).popUntil((r) => r.isFirst);
  }

  void _openRelated(int id) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => FormulaDetailScreen(formulaId: id)),
    );
  }

  Future<void> _delete() async {
    final f = _formula;
    if (f == null) return;
    final ok = await showConfirmDialog(context, title: '删除「${f.name}」？', message: '会从「我的方」永久删除这首自拟方，不能恢复。', confirmLabel: '删除', danger: true);
    if (!ok || !mounted) return;
    try {
      await appState.repo.deleteFormula(f.id);
      if (!mounted) return;
      appState.readerFormulaId = null;
      appState.bumpData();
      showSnack(context, '已删除自拟方「${f.name}」');
      Navigator.of(context).popUntil((r) => r.isFirst);
    } catch (error) {
      if (mounted) showSnack(context, error.toString(), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final f = _formula;
    return Scaffold(
      backgroundColor: AppColors.paper,
      appBar: AppBar(
        backgroundColor: AppColors.paperLight,
        title: Text(f?.name ?? '读方', style: serifStyle(size: 20, weight: FontWeight.w700, color: AppColors.ink)),
      ),
      body: _loading
          ? const LoadingPane(message: '正在展开方剂…')
          : _error != null || f == null
              ? ErrorPane(title: '无法读方', message: _error ?? '方剂不存在', onRetry: _load)
              : SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(18, 18, 18, 40),
                  child: FormulaDetailBody(
                    formula: f,
                    lineage: _lineage,
                    onOpenFormula: _openRelated,
                    onUse: _use,
                    onEdit: f.isBuiltin ? null : _edit,
                    onDelete: f.isBuiltin ? null : _delete,
                  ),
                ),
    );
  }
}

/// Reading pane shared by desktop and pushed mobile screen.
class FormulaDetailBody extends StatelessWidget {
  const FormulaDetailBody({
    super.key,
    required this.formula,
    required this.onUse,
    this.onEdit,
    this.onDelete,
    this.lineage,
    this.onOpenFormula,
  });

  final FormulaData formula;
  final VoidCallback onUse;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final FormulaLineage? lineage;
  final ValueChanged<int>? onOpenFormula;

  void _openHerb(BuildContext context, FormulaItemData item) {
    final id = item.herbId;
    if (id == null) {
      showSnack(context, '药库未收录「${item.herbName}」，暂时没有可读的药性档案。', error: true);
      return;
    }
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => HerbDetailPage(herbId: id)));
  }

  @override
  Widget build(BuildContext context) {
    final f = formula;
    final hasAnyClassicalText = [
      f.functionText,
      f.indicationText,
      f.usageText,
      f.analysisText,
      f.modificationText,
      f.cautionText,
      f.mnemonic,
    ].any((e) => e != null && e.trim().isNotEmpty);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SealMark(size: 54, char: f.name.isEmpty ? '方' : f.name.characters.first, color: AppColors.ink),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(f.name, style: serifStyle(size: 29, height: 1.3)),
                      if (f.isBuiltin)
                        const TagBadge(label: '内置底方', background: AppColors.inkMist, foreground: AppColors.ink, fontSize: 10.5, padding: EdgeInsets.symmetric(horizontal: 7, vertical: 3))
                      else
                        const TagBadge(label: '我的方', background: AppColors.goldSoft, foreground: AppColors.amber, fontSize: 10.5, padding: EdgeInsets.symmetric(horizontal: 7, vertical: 3)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      if (f.source != null && f.source!.isNotEmpty) _meta('出处', f.source!),
                      if (f.alias != null && f.alias!.isNotEmpty) _meta(f.isBuiltin ? '别名' : '来源', f.alias!),
                      if (f.category != null && f.category!.isNotEmpty) _meta('分类', f.category!),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              onPressed: onUse,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.ink,
                foregroundColor: AppColors.paperLight,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
              icon: const Icon(Icons.edit_note_rounded, size: 18),
              label: Text(f.isBuiltin ? '以此底方配药' : '用此方配药（复制）'),
            ),
            if (onEdit != null)
              OutlinedButton.icon(onPressed: onEdit, icon: const Icon(Icons.edit_outlined, size: 17), label: const Text('编辑此方')),
            if (onDelete != null)
              TextButton.icon(
                onPressed: onDelete,
                style: TextButton.styleFrom(foregroundColor: AppColors.danger),
                icon: const Icon(Icons.delete_outline_rounded, size: 17),
                label: const Text('删除'),
              ),
          ],
        ),
        const SizedBox(height: 14),
        const SoftDivider(),
        const SizedBox(height: 16),
        Row(
          children: [
            Text('组成', style: serifStyle(size: 19, height: 1.35)),
            const SizedBox(width: 8),
            Text('${f.items.length} 味 · 点药名读药性档案', style: sansStyle(size: 11.5, color: AppColors.textMuted)),
          ],
        ),
        const SizedBox(height: 9),
        LayoutBuilder(
          builder: (context, constraints) {
            final tileWidth = constraints.maxWidth >= 620 ? 200.0 : constraints.maxWidth;
            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final item in f.items)
                  SizedBox(
                    width: tileWidth,
                    child: _IngredientTile(item: item, onTap: () => _openHerb(context, item)),
                  ),
              ],
            );
          },
        ),
        if (f.items.any((e) => e.note != null && e.note!.isNotEmpty)) ...[
          const SizedBox(height: 9),
          Text(
            f.items.where((e) => e.note != null && e.note!.isNotEmpty).map((e) => '${e.herbName}：${e.note}').join('　'),
            style: sansStyle(size: 11.5, color: AppColors.textMuted, height: 1.65),
          ),
        ],
        if (f.items.any((e) => e.herbId == null)) ...[
          const SizedBox(height: 8),
          Text(
            '药库暂未收录：${f.items.where((e) => e.herbId == null).map((e) => e.herbName).join('、')}。方中仍保留其名称与用量，暂无药性资料可读。',
            style: sansStyle(size: 11.8, color: AppColors.amber, height: 1.6),
          ),
        ],
        if (lineage != null) ...[
          const SizedBox(height: 4),
          FormulaLineageSection(formula: f, lineage: lineage!, onOpenFormula: onOpenFormula),
        ],
        const SizedBox(height: 19),
        if (f.functionText != null && f.functionText!.isNotEmpty)
          FormulaReadBlock(title: '功用', text: f.functionText!, icon: Icons.auto_awesome_outlined, accent: AppColors.cinnabar, emphasize: true),
        if (f.indicationText != null && f.indicationText!.isNotEmpty)
          FormulaReadBlock(title: '主治', text: f.indicationText!, icon: Icons.healing_outlined, accent: AppColors.jade),
        if (f.usageText != null && f.usageText!.isNotEmpty)
          FormulaReadBlock(title: '用法', text: f.usageText!, icon: Icons.soup_kitchen_outlined, accent: AppColors.blue),
        if (f.analysisText != null && f.analysisText!.isNotEmpty)
          FormulaReadBlock(title: '方解', text: f.analysisText!, icon: Icons.account_tree_outlined, accent: AppColors.ink),
        if (f.modificationText != null && f.modificationText!.isNotEmpty)
          FormulaReadBlock(title: '加减变化', text: f.modificationText!, icon: Icons.tune_rounded, accent: AppColors.jade),
        if (f.cautionText != null && f.cautionText!.isNotEmpty)
          FormulaReadBlock(title: '使用注意', text: f.cautionText!, icon: Icons.gpp_maybe_outlined, accent: AppColors.danger, emphasize: true),
        if (f.mnemonic != null && f.mnemonic!.isNotEmpty)
          FormulaReadBlock(title: '方歌', text: f.mnemonic!, icon: Icons.music_note_outlined, accent: AppColors.amber),
        if (!f.isBuiltin && !hasAnyClassicalText)
          const InfoNote(
            text: '这是你保存的自拟方：读方页展示组成、剂量与来源底方；功用、主治、方解等未填写，原方内容请参读底方。',
            color: AppColors.goldSoft,
            iconColor: AppColors.amber,
          ),
        const SizedBox(height: 4),
        InfoNote(
          text: f.isBuiltin
              ? '方剂与参考用量为学习示例整理（非教材逐字原文），不替代医师辨证处方；使用前请核对最新教材、药典与患者情况。'
              : '自拟方仅供学习与组方思路记录，不构成处方；剂量、禁忌与疗效须由医师核对。',
          color: AppColors.amberSoft,
          iconColor: AppColors.amber,
        ),
      ],
    );
  }

  Widget _meta(String label, String value) {
    return Text('$label：$value', style: sansStyle(size: 12, color: AppColors.textMuted, height: 1.5));
  }
}

class _IngredientTile extends StatelessWidget {
  const _IngredientTile({required this.item, required this.onTap});

  final FormulaItemData item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final missing = item.herbId == null;
    return Material(
      color: missing ? AppColors.paper : AppColors.paperLight,
      borderRadius: BorderRadius.circular(11),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(9, 8, 9, 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: AppColors.lineSoft),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              FormulaRoleBadge(role: item.role, size: 26),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 5,
                      runSpacing: 2,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(item.herbName, style: serifStyle(size: 16.5, height: 1.35)),
                        if (item.doseText != null && item.doseText!.isNotEmpty)
                          Text(item.doseText!, style: sansStyle(size: 11.3, color: AppColors.textMuted, height: 1.4)),
                      ],
                    ),
                    if (missing)
                      Text('药库未收录', style: sansStyle(size: 10.5, color: AppColors.amber, height: 1.4)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, size: 16, color: AppColors.textFaint),
            ],
          ),
        ),
      ),
    );
  }
}
