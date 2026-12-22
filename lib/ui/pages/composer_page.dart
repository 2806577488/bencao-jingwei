import 'package:material_ui/material_ui.dart';

import '../../app_state.dart';
import '../../data/catalog.dart';
import '../../data/herb_safety.dart';
import '../../data/models.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/formula_widgets.dart';
import '../widgets/herb_picker_dialog.dart';
import 'herb_detail_page.dart';

class _ConflictPair {
  const _ConflictPair(this.a, this.b, this.rel);
  final String a;
  final String b;
  final String rel;
}

class _ItemEditResult {
  const _ItemEditResult(this.role, this.dose, this.note);
  final String role;
  final String dose;
  final String note;
}

class ComposerPage extends StatefulWidget {
  const ComposerPage({super.key});

  @override
  State<ComposerPage> createState() => _ComposerPageState();
}

class _ComposerPageState extends State<ComposerPage> {
  FormulaDraft? _draft;
  List<HerbData> _allHerbs = [];
  Map<int, HerbData> _herbById = {};
  int? _selected;
  bool _loading = true;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _draft = appState.formulaDraft;
    _selected = _firstLinked(_draft);
    _load();
  }

  int? _firstLinked(FormulaDraft? draft) {
    if (draft == null) return null;
    for (var i = 0; i < draft.items.length; i++) {
      if (draft.items[i].herbId != null) return i;
    }
    return draft.items.isEmpty ? null : 0;
  }

  Future<void> _load() async {
    try {
      final herbs = await appState.repo.allHerbs();
      if (!mounted) return;
      setState(() {
        _allHerbs = herbs;
        _herbById = {for (final h in herbs) h.id: h};
        _loading = false;
        _error = null;
        _selected ??= _firstLinked(_draft);
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  void _setDraft(FormulaDraft? next) {
    appState.formulaDraft = next;
    setState(() {
      _draft = next;
      _selected = _firstLinked(next);
    });
  }

  Future<void> _chooseBase() async {
    final current = _draft;
    if (current != null && current.items.isNotEmpty) {
      final ok = await showConfirmDialog(
        context,
        title: '换一首底方？',
        message: '当前配药台里的组成会被新底方替换。已经存进「我的方」的内容不受影响。',
        confirmLabel: '继续选底方',
      );
      if (!ok || !mounted) return;
    }
    List<FormulaData> formulas;
    try {
      formulas = await appState.repo.listFormulas();
    } catch (error) {
      if (mounted) showSnack(context, error.toString(), error: true);
      return;
    }
    if (!mounted) return;
    final chosen = await showDialog<FormulaData>(
      context: context,
      builder: (_) => _BaseFormulaPicker(formulas: formulas),
    );
    if (chosen == null || !mounted) return;
    final draft = FormulaDraft.fromFormula(chosen, editing: false);
    _setDraft(draft);
    appState.readerFormulaId = chosen.id;
    showSnack(context, '已装入底方「${chosen.name}」：可继续加味、去味、改角色或剂量。');
  }

  Future<void> _startEmpty() async {
    final current = _draft;
    if (current != null && current.items.isNotEmpty) {
      final ok = await showConfirmDialog(
        context,
        title: '清空配药台？',
        message: '当前的组成会被清空，已保存的「我的方」和内置底方不受影响。',
        confirmLabel: '清空',
        danger: true,
      );
      if (!ok || !mounted) return;
    }
    _setDraft(FormulaDraft.empty());
  }

  Future<void> _addHerb() async {
    final draft = _draft;
    if (draft == null) return;
    final existing = {for (final e in draft.items) if (e.herbId != null) e.herbId!};
    final herb = await showDialog<HerbData>(
      context: context,
      builder: (_) => HerbPickerDialog(
        herbs: _allHerbs,
        existingIds: existing,
        title: '加一味药',
        hintText: '搜药名、别名、拉丁名，或药类（如补气）…',
      ),
    );
    if (herb == null || !mounted) return;
    draft.items.add(FormulaDraftItem(
      herbId: herb.id,
      herbName: herb.nameCn,
      role: 'add',
      doseText: '',
      note: '',
    ));
    setState(() {
      _selected = draft.items.length - 1;
    });
    showSnack(context, '已加入「${herb.nameCn}」：在左侧点它可看药性，点右侧调整可填剂量与角色。');
  }

  void _removeItem(int index) {
    final draft = _draft;
    if (draft == null || index < 0 || index >= draft.items.length) return;
    final name = draft.items[index].herbName;
    setState(() {
      draft.items.removeAt(index);
      if (draft.items.isEmpty) {
        _selected = null;
      } else if (_selected == null) {
        _selected = 0;
      } else if (_selected! > index) {
        _selected = _selected! - 1;
      } else if (_selected! >= draft.items.length) {
        _selected = draft.items.length - 1;
      }
    });
    showSnack(context, '已从方中去掉「$name」');
  }

  Future<void> _editItem(int index) async {
    final draft = _draft;
    if (draft == null || index < 0 || index >= draft.items.length) return;
    final item = draft.items[index];
    final result = await showDialog<_ItemEditResult>(
      context: context,
      builder: (_) => _ItemEditDialog(herbName: item.herbName, role: item.role, dose: item.doseText, note: item.note),
    );
    if (result == null || !mounted) return;
    setState(() {
      item.role = result.role;
      item.doseText = result.dose;
      item.note = result.note;
    });
  }

  Future<void> _saveFormula() async {
    final draft = _draft;
    if (draft == null || _saving) return;
    if (draft.items.isEmpty) {
      showSnack(context, '方中还没有药，先取底方或加一味药再保存。', error: true);
      return;
    }
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _SaveFormulaDialog(initialName: draft.name, editing: draft.savedFormulaId != null),
    );
    if (name == null || !mounted) return;
    draft.name = name.trim();
    final wasEditing = draft.savedFormulaId != null;
    setState(() => _saving = true);
    try {
      final input = draft.toInput();
      int id;
      if (wasEditing) {
        id = draft.savedFormulaId!;
        await appState.repo.updateFormula(id, input);
      } else {
        id = await appState.repo.createFormula(input);
        draft.savedFormulaId = id;
      }
      if (!mounted) return;
      appState.readerFormulaId = id;
      showSnack(context, '已${wasEditing ? '保存修改' : '存为我的方'}：「${draft.name}」在「读方 · 我的方」里。');
      appState.bumpData();
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      showSnack(context, error.toString(), error: true);
    }
  }

  Future<void> _openBaseReader() async {
    final base = _draft?.base;
    if (base == null) return;
    appState.openFormulaReader(base.id);
  }

  void _openHerbDetail(HerbData herb) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => HerbDetailPage(herbId: herb.id)));
  }

  @override
  Widget build(BuildContext context) {
    final desktop = MediaQuery.sizeOf(context).width >= 1220;
    return SingleChildScrollView(
      padding: pagePadding(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildHeader(context),
          const SizedBox(height: 20),
          if (_loading && _allHerbs.isEmpty)
            const LoadingPane(message: '正在展开配药台…')
          else if (_error != null && _allHerbs.isEmpty)
            ErrorPane(title: '配药台加载失败', message: _error!, onRetry: _load)
          else if (_draft == null)
            _buildNoDraft()
          else if (desktop)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _buildCompositionCard()),
                const SizedBox(width: 20),
                SizedBox(
                  width: 360,
                  child: Column(
                    children: [
                      _buildSelectedHerbCard(),
                      const SizedBox(height: 14),
                      _buildSummaryCard(),
                    ],
                  ),
                ),
              ],
            )
          else
            Column(
              children: [
                _buildCompositionCard(),
                const SizedBox(height: 14),
                _buildSelectedHerbCard(),
                const SizedBox(height: 14),
                _buildSummaryCard(),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final draft = _draft;
    final saved = draft?.savedFormulaId != null;
    return PageHeader(
      kicker: '配药台 · FORMULA WORKBENCH',
      title: '配药台：拿一首底方，边看药性边加减',
      subtitle: '选底方 → 看每味药的性味、归经、功效，按你的思路加味或去味、调角色与剂量 → 存为「我的方」。这是组方学习与思路整理工具，不生成处方。',
      action: draft == null
          ? null
          : Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                OutlinedButton.icon(
                  onPressed: _chooseBase,
                  icon: const Icon(Icons.menu_book_rounded, size: 17),
                  label: const Text('取底方'),
                ),
                FilledButton.icon(
                  onPressed: _saving ? null : _saveFormula,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.ink,
                    foregroundColor: AppColors.paperLight,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  ),
                  icon: _saving
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.paperLight))
                      : const Icon(Icons.save_outlined, size: 18),
                  label: Text(saved ? '保存修改' : '存为我的方'),
                ),
                TextButton(
                  onPressed: _startEmpty,
                  child: const Text('清空重来'),
                ),
              ],
            ),
    );
  }

  Widget _buildNoDraft() {
    return PaperCard(
      padding: const EdgeInsets.fromLTRB(24, 30, 24, 30),
      child: Column(
        children: [
          const SealMark(size: 58, char: '方', color: AppColors.ink),
          const SizedBox(height: 16),
          Text('配药台还是空的', style: serifStyle(size: 24, height: 1.35)),
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Text(
              '先取一首熟悉的底方（比如麻黄汤、逍遥散、二陈汤），就能边看药性边加加减减；也可以从一张空白自拟方开始。',
              textAlign: TextAlign.center,
              style: sansStyle(size: 13.5, color: AppColors.textMuted, height: 1.75),
            ),
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            alignment: WrapAlignment.center,
            children: [
              FilledButton.icon(
                onPressed: _chooseBase,
                style: FilledButton.styleFrom(backgroundColor: AppColors.ink, foregroundColor: AppColors.paperLight, padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14)),
                icon: const Icon(Icons.menu_book_rounded, size: 19),
                label: const Text('选一首底方'),
              ),
              OutlinedButton.icon(
                onPressed: _startEmpty,
                icon: const Icon(Icons.add_rounded, size: 19),
                label: const Text('从空白自拟方开始'),
              ),
              TextButton(
                onPressed: () => appState.navigate(AppSection.formulas),
                child: const Text('先去读方看看'),
              ),
            ],
          ),
          const SizedBox(height: 18),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: const InfoNote(
              text: '配药台只在你本机保存方剂组成与笔记，不发送任何数据；是否适合患者、剂量与煎服法必须由医师辨证决定。',
              color: AppColors.amberSoft,
              iconColor: AppColors.amber,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompositionCard() {
    final draft = _draft!;
    final base = draft.base;
    return PaperCard(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(draft.name, style: serifStyle(size: 25, height: 1.35)),
                    const SizedBox(height: 5),
                    Wrap(
                      spacing: 7,
                      runSpacing: 5,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        TagBadge(
                          label: draft.savedFormulaId != null ? '我的方 · 已保存' : '草稿 · 未保存',
                          background: draft.savedFormulaId != null ? AppColors.jadeSoft : AppColors.goldSoft,
                          foreground: draft.savedFormulaId != null ? AppColors.jade : AppColors.amber,
                          fontSize: 10.8,
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                        ),
                        if (base != null)
                          TagBadge(
                            label: '底方：${base.name}',
                            background: AppColors.inkMist,
                            foreground: AppColors.ink,
                            fontSize: 10.8,
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                          ),
                        Text('${draft.items.length} 味', style: sansStyle(size: 12, color: AppColors.textMuted)),
                      ],
                    ),
                    if (base != null && base.source != null && base.source!.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text('${base.source} · ${base.category ?? '方剂'}', style: sansStyle(size: 11.8, color: AppColors.textMuted, height: 1.5)),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.tonalIcon(
                onPressed: _addHerb,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.inkMist,
                  foregroundColor: AppColors.ink,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                ),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('加一味药'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const SoftDivider(),
          const SizedBox(height: 10),
          if (draft.items.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Column(
                children: [
                  const Icon(Icons.spa_outlined, size: 28, color: AppColors.textFaint),
                  const SizedBox(height: 8),
                  Text('方中还没有药', style: serifStyle(size: 17, color: AppColors.textSoft)),
                  const SizedBox(height: 4),
                  Text('点右上角「加一味药」，或取一首底方作为起点。', style: sansStyle(size: 12.3, color: AppColors.textMuted)),
                ],
              ),
            )
          else
            for (var i = 0; i < draft.items.length; i++) _buildIngredientRow(i, draft.items[i]),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              OutlinedButton.icon(
                onPressed: _addHerb,
                icon: const Icon(Icons.add_rounded, size: 17),
                label: const Text('加一味药'),
              ),
              if (draft.items.isNotEmpty)
                TextButton.icon(
                  onPressed: () => _removeAllWithConfirm(),
                  icon: const Icon(Icons.delete_sweep_outlined, size: 17),
                  label: const Text('清空方中药物'),
                ),
              Text('点任意一味药 → 右侧看药性', style: sansStyle(size: 11.3, color: AppColors.textFaint)),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _removeAllWithConfirm() async {
    final ok = await showConfirmDialog(
      context,
      title: '清空方中药物？',
      message: '会把当前方中的药材全部移除，只保留一个空草稿；已保存的「我的方」和内置底方不受影响。',
      confirmLabel: '清空',
      danger: true,
    );
    if (!ok || !mounted) return;
    final draft = _draft;
    if (draft == null) return;
    setState(() {
      draft.items.clear();
      draft.savedFormulaId = null;
      _selected = null;
    });
  }

  Widget _buildIngredientRow(int index, FormulaDraftItem item) {
    final herb = item.herbId == null ? null : _herbById[item.herbId];
    final selected = _selected == index;
    final qiw = herb == null ? '' : [...herb.qiLabels, ...herb.weiLabels].join('、');
    final organs = herb?.organs.join('、') ?? '';
    final effects = herb == null ? <EffectLink>[] : herb.distinctEffects;
    final topEffects = effects.take(4).toList();
    final toxic = herb != null && herb.duLabels.any((d) => d != '无毒');
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Material(
        color: selected ? AppColors.inkMist.withValues(alpha: 0.55) : AppColors.paper,
        borderRadius: BorderRadius.circular(13),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => setState(() => _selected = index),
          child: Container(
            padding: const EdgeInsets.fromLTRB(10, 9, 5, 9),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: selected ? AppColors.ink.withValues(alpha: 0.32) : AppColors.lineSoft),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FormulaRoleBadge(role: item.role, size: 28),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 7,
                        runSpacing: 3,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(item.herbName, style: serifStyle(size: 19, height: 1.3)),
                          if (herb?.isVariant ?? false) VariantBadge(herb: herb!, fontSize: 10),
                          if (item.doseText.trim().isNotEmpty)
                            Text(item.doseText.trim(), style: sansStyle(size: 12, color: AppColors.textMuted, height: 1.4)),
                          if (herb == null)
                            const TagBadge(label: '药库未收录', background: AppColors.amberSoft, foreground: AppColors.amber, fontSize: 10, padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2)),
                          if (toxic)
                            TagBadge(label: herb.duLabels.join('、'), background: AppColors.dangerSoft, foreground: AppColors.danger, fontSize: 10, padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2)),
                          if (herb?.hasGuide ?? false)
                            const TagBadge(label: '引经', icon: Icons.alt_route_rounded, background: AppColors.jadeSoft, foreground: AppColors.jade, fontSize: 10, padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2)),
                          if (herb != null && safetyNoteForHerb(herb.nameCn, herb.parentName) != null)
                            const TagBadge(label: '肝损伤风险', icon: Icons.warning_amber_rounded, background: AppColors.dangerSoft, foreground: AppColors.danger, fontSize: 10, padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2)),
                        ],
                      ),
                      const SizedBox(height: 4),
                      if (herb == null)
                        Text('没有可读的药性资料；仍保留在方中，可点右侧调整备注。', style: sansStyle(size: 11.5, color: AppColors.amber, height: 1.5))
                      else ...[
                        Text(
                          '${qiw.isEmpty ? '性味未录入' : qiw}${organs.isEmpty ? '' : ' · 归 $organs'}',
                          style: sansStyle(size: 11.8, color: AppColors.textSoft, height: 1.55),
                        ),
                        if (topEffects.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            '功效：${topEffects.map((e) => e.label).join('、')}${effects.length > topEffects.length ? ' 等 ${effects.length} 项' : ''}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: sansStyle(size: 11.6, color: AppColors.textMuted, height: 1.55),
                          ),
                        ],
                      ],
                      if (item.note.trim().isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text('注：${item.note.trim()}', style: sansStyle(size: 11.3, color: AppColors.textMuted, height: 1.5)),
                      ],
                    ],
                  ),
                ),
                IconButton(
                  tooltip: '调整角色与剂量',
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                  padding: const EdgeInsets.all(6),
                  icon: const Icon(Icons.tune_rounded, size: 17, color: AppColors.textMuted),
                  onPressed: () => _editItem(index),
                ),
                IconButton(
                  tooltip: '移除这味药',
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                  padding: const EdgeInsets.all(6),
                  icon: const Icon(Icons.close_rounded, size: 18, color: AppColors.textMuted),
                  onPressed: () => _removeItem(index),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSelectedHerbCard() {
    final draft = _draft;
    HerbData? herb;
    FormulaDraftItem? item;
    if (draft != null && _selected != null && _selected! >= 0 && _selected! < draft.items.length) {
      item = draft.items[_selected!];
      herb = item.herbId == null ? null : _herbById[item.herbId];
    }
    return PaperCard(
      padding: const EdgeInsets.fromLTRB(17, 15, 17, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.spa_outlined, size: 18, color: AppColors.ink),
              const SizedBox(width: 7),
              Text('这味药的药性', style: serifStyle(size: 18, height: 1.35)),
              const Spacer(),
              if (herb != null)
                TextButton(
                  onPressed: () => _openHerbDetail(herb!),
                  style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2), minimumSize: const Size(0, 28)),
                  child: const Text('完整档案 →', style: TextStyle(fontSize: 11.8)),
                ),
            ],
          ),
          const SizedBox(height: 9),
          if (item == null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Text('点左侧任意一味药，这里会显示它的性味、归经、功效与主治线索；配药时药性随手可查。', style: sansStyle(size: 12.5, color: AppColors.textMuted, height: 1.7)),
            )
          else if (herb == null)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: AppColors.amberSoft.withValues(alpha: 0.6), borderRadius: BorderRadius.circular(11)),
              child: Text('「${item.herbName}」尚未被药材库收录，所以没有可显示的药性、归经与功效。\n\n仍可保留在方中并记录用量/备注；如需完整药性，请先到药材库新增这味药，或检查名称是否与药库一致。', style: sansStyle(size: 12.3, color: AppColors.textSoft, height: 1.7)),
            )
          else ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SealMark(size: 40, char: herb.nameCn.characters.first, color: AppColors.ink),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 7,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(herb.nameCn, style: serifStyle(size: 21, height: 1.3)),
                          VariantBadge(herb: herb, fontSize: 10.3),
                          FormulaRoleBadge(role: item.role, size: 23),
                          if (herb.hasGuide)
                            const TagBadge(label: '有引经记载', icon: Icons.alt_route_rounded, background: AppColors.jadeSoft, foreground: AppColors.jade, fontSize: 10.3, padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2)),
                          if (safetyNoteForHerb(herb.nameCn, herb.parentName) != null)
                            const TagBadge(label: '肝损伤风险', icon: Icons.warning_amber_rounded, background: AppColors.dangerSoft, foreground: AppColors.danger, fontSize: 10.3, padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2)),
                          if (herb.duLabels.any((d) => d != '无毒'))
                            TagBadge(label: herb.duLabels.join('、'), background: AppColors.dangerSoft, foreground: AppColors.danger, fontSize: 10.3, padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2)),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${[...herb.qiLabels, ...herb.weiLabels].join('、')}${herb.organs.isEmpty ? '' : ' · 归 ${herb.organs.join('、')} 经'}',
                        style: sansStyle(size: 12.2, color: AppColors.textSoft, height: 1.55),
                      ),
                      if (herb.isVariant && herb.variantNote != null && herb.variantNote!.isNotEmpty) ...[
                        const SizedBox(height: 5),
                        Text(
                          '${herb.variantKindLabel}${herb.parentName == null ? '' : ' · 同组 ${herb.parentName}'}：${herb.variantNote!}',
                          style: sansStyle(size: 11.3, color: AppColors.textMuted, height: 1.6),
                        ),
                      ],
                      if (item.doseText.trim().isNotEmpty)
                        Text('本稿用量：${item.doseText.trim()}', style: sansStyle(size: 11.5, color: AppColors.textMuted, height: 1.5)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 11),
            _propLabel('功效'),
            const SizedBox(height: 5),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final e in herb.distinctEffects)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(color: AppColors.paper, borderRadius: BorderRadius.circular(7), border: Border.all(color: AppColors.lineSoft)),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(e.label, style: sansStyle(size: 12, color: AppColors.text, weight: FontWeight.w500, height: 1.35)),
                        if (e.lv > 0) ...[const SizedBox(width: 5), LevelDots(lv: e.lv, showLabel: false, size: 5.5, gap: 2)],
                      ],
                    ),
                  ),
              ],
            ),
            if (herb.effectRaw != null && herb.effectRaw!.isNotEmpty && herb.effectRaw != herb.distinctEffects.map((e) => e.label).join('，')) ...[
              const SizedBox(height: 6),
              Text('原文：${herb.effectRaw!}', style: sansStyle(size: 11.5, color: AppColors.textMuted, height: 1.65)),
            ],
            const SizedBox(height: 10),
            _propLabel('主治 / 应用线索'),
            const SizedBox(height: 4),
            Text(
              herb.indicationRaw == null || herb.indicationRaw!.isEmpty ? '未收录主治原文，可到完整档案查看或补充。' : herb.indicationRaw!,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              style: sansStyle(size: 12.2, color: AppColors.textSoft, height: 1.65),
            ),
            const SizedBox(height: 10),
            _buildGuideBlock(herb),
            if (safetyNoteForHerb(herb.nameCn, herb.parentName) != null) ...[
              const SizedBox(height: 10),
              InfoNote(
                text: safetyNoteForHerb(herb.nameCn, herb.parentName)!,
                color: AppColors.dangerSoft,
                iconColor: AppColors.danger,
                icon: Icons.gpp_maybe_outlined,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              ),
            ] else if (herb.duLabels.any((d) => d != '无毒')) ...[
              const SizedBox(height: 10),
              InfoNote(
                text: '${herb.nameCn}有「${herb.duLabels.join('、')}」记载：剂量、炮制、煎服法与禁忌须严格核对，切勿自行尝试。',
                color: AppColors.dangerSoft,
                iconColor: AppColors.danger,
                icon: Icons.gpp_maybe_outlined,
                padding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _propLabel(String text) => Text(text, style: sansStyle(size: 11.3, weight: FontWeight.w700, color: AppColors.textMuted, height: 1.4).copyWith(letterSpacing: 0.6));

  String _guideDestination(GuidingLink g) {
    if (g.kind == 'jingluo' && g.target != null && g.target!.isNotEmpty) {
      final meridian = kMeridianByOrgan[g.target!];
      return '引向 ${g.target}${meridian == null ? '' : '（$meridian）'}';
    }
    if (g.kind == 'fangwei' && g.dir != null && g.dir!.isNotEmpty) {
      return kGuideDirLabels[g.dir] ?? g.dir!;
    }
    if (g.target != null && g.target!.isNotEmpty) return g.target!;
    if (g.dir != null && g.dir!.isNotEmpty) return kGuideDirLabels[g.dir] ?? g.dir!;
    return '';
  }

  Widget _buildGuideBlock(HerbData herb) {
    final guides = herb.ownGuides.toList();
    final has = guides.isNotEmpty;
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 9, 10, 9),
      decoration: BoxDecoration(
        color: has ? AppColors.jadeSoft.withValues(alpha: 0.55) : AppColors.paper,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: has ? AppColors.jade.withValues(alpha: 0.22) : AppColors.lineSoft),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.alt_route_rounded, size: 16, color: has ? AppColors.jade : AppColors.textMuted),
              const SizedBox(width: 6),
              Text('引经 / 使药 / 药引', style: sansStyle(size: 11.3, weight: FontWeight.w700, color: has ? AppColors.jade : AppColors.textMuted, height: 1.4).copyWith(letterSpacing: 0.4)),
              const Spacer(),
              Text(has ? '有 ${guides.length} 条记载' : '未确证 / 未收录', style: sansStyle(size: 10.8, color: has ? AppColors.jade : AppColors.textFaint, height: 1.4)),
            ],
          ),
          if (!has)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                herb.isGuide == 1
                    ? '有引经 / 使药标记，但具体引导条目尚未展开；请到完整档案查看。'
                    : '本库未收录这味药的引经 / 使药 / 药引记载；未收录不等于不能引经，也不等于能引经。',
                style: sansStyle(size: 11.2, color: AppColors.textMuted, height: 1.6),
              ),
            )
          else
            for (final g in guides)
              Padding(
                padding: const EdgeInsets.only(top: 7),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        TagBadge(
                          label: g.procName == null ? g.roleLabel : '${g.roleLabel} · ${g.procName}',
                          background: AppColors.paperLight,
                          foreground: AppColors.jade,
                          fontSize: 10.8,
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        ),
                        if (_guideDestination(g).isNotEmpty)
                          Text(_guideDestination(g), style: sansStyle(size: 12, weight: FontWeight.w600, color: AppColors.text, height: 1.5)),
                      ],
                    ),
                    if (g.quote != null && g.quote!.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          '“${g.quote!}”${g.refTitle == null || g.refTitle!.isEmpty ? '' : ' · ${g.refTitle}'}',
                          style: sansStyle(size: 11, color: AppColors.textMuted, height: 1.55),
                        ),
                      ),
                  ],
                ),
              ),
        ],
      ),
    );
  }

  List<_ConflictPair> _findConflicts(FormulaDraft draft) {
    final result = <_ConflictPair>[];
    final seen = <String>{};
    final linked = <HerbData>[];
    for (final item in draft.items) {
      final h = item.herbId == null ? null : _herbById[item.herbId];
      if (h != null) linked.add(h);
    }
    for (var i = 0; i < linked.length; i++) {
      for (var j = i + 1; j < linked.length; j++) {
        final a = linked[i], b = linked[j];
        for (final rel in [...a.relations, ...b.relations]) {
          if (!rel.isContraindicated) continue;
          final matches = (rel.aId == a.id && rel.bId == b.id) || (rel.aId == b.id && rel.bId == a.id);
          if (!matches) continue;
          final ids = [a.id, b.id]..sort();
          final key = '${ids[0]}-${ids[1]}-${rel.rel}';
          if (!seen.add(key)) continue;
          result.add(_ConflictPair(a.nameCn, b.nameCn, rel.relLabel));
        }
      }
    }
    return result;
  }

  Widget _buildSummaryCard() {
    final draft = _draft!;
    final linked = <HerbData>[];
    var unlinked = 0;
    for (final item in draft.items) {
      final h = item.herbId == null ? null : _herbById[item.herbId];
      if (h == null) {
        unlinked++;
      } else {
        linked.add(h);
      }
    }
    final cold = linked.where((h) => h.qiLabels.any((q) => q == '寒' || q == '凉')).length;
    final warm = linked.where((h) => h.qiLabels.any((q) => q == '温' || q == '热')).length;
    final neutral = linked.where((h) => h.qiLabels.contains('平')).length;
    final organCount = <String, int>{};
    for (final h in linked) {
      for (final o in h.organs) {
        organCount[o] = (organCount[o] ?? 0) + 1;
      }
    }
    final topOrgans = organCount.entries.toList()..sort((a, b) {
      final c = b.value.compareTo(a.value);
      return c != 0 ? c : a.key.compareTo(b.key);
    });
    final roleCounts = <String, int>{};
    for (final item in draft.items) {
      roleCounts[item.role] = (roleCounts[item.role] ?? 0) + 1;
    }
    final conflicts = _findConflicts(draft);
    final guideTags = <String>{};
    for (final h in linked) {
      for (final g in h.ownGuides) {
        String suffix = '';
        if (g.kind == 'jingluo' && g.target != null) {
          suffix = ' · ${g.target}';
        } else if (g.kind == 'fangwei' && g.dir != null) {
          suffix = ' · ${kGuideDirLabels[g.dir] ?? g.dir}';
        }
        guideTags.add('${h.nameCn} · ${g.roleLabel}$suffix');
      }
    }
    final base = draft.base;
    return PaperCard(
      padding: const EdgeInsets.fromLTRB(17, 15, 17, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.fact_check_outlined, size: 18, color: AppColors.ink),
              const SizedBox(width: 7),
              Text('方义速览', style: serifStyle(size: 18, height: 1.35)),
              const Spacer(),
              Text('${draft.items.length} 味', style: sansStyle(size: 12, color: AppColors.textMuted)),
            ],
          ),
          const SizedBox(height: 11),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              TagBadge(label: '寒凉 $cold', background: AppColors.blueSoft, foreground: AppColors.blue, fontSize: 11.5, padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4)),
              TagBadge(label: '温热 $warm', background: AppColors.cinnabarSoft, foreground: AppColors.cinnabarDark, fontSize: 11.5, padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4)),
              TagBadge(label: '平 $neutral', background: AppColors.paperDark, foreground: AppColors.textSoft, fontSize: 11.5, padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4)),
            ],
          ),
          if (unlinked > 0) ...[
            const SizedBox(height: 6),
            Text('其中 $unlinked 味药库未收录，未纳入药性统计。', style: sansStyle(size: 11.3, color: AppColors.amber, height: 1.5)),
          ],
          const SizedBox(height: 11),
          _propLabel('君臣佐使 / 角色'),
          const SizedBox(height: 5),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final role in kFormulaRoles.keys)
                if ((roleCounts[role] ?? 0) > 0)
                  TagBadge(
                    label: '${kFormulaRoles[role]} ${roleCounts[role]}',
                    background: formulaRoleBackground(role),
                    foreground: formulaRoleColor(role),
                    fontSize: 11.3,
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  ),
            ],
          ),
          if (topOrgans.isNotEmpty) ...[
            const SizedBox(height: 11),
            _propLabel('归经覆盖（按味数）'),
            const SizedBox(height: 5),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final e in topOrgans.take(7))
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(color: AppColors.inkMist.withValues(alpha: 0.65), borderRadius: BorderRadius.circular(7)),
                    child: Text('${e.key} ${e.value}', style: sansStyle(size: 11.3, color: AppColors.ink, height: 1.4)),
                  ),
              ],
            ),
          ],
          if (guideTags.isNotEmpty) ...[
            const SizedBox(height: 11),
            _propLabel('引经 / 使药 / 药引'),
            const SizedBox(height: 5),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final tag in guideTags)
                  TagBadge(
                    label: tag,
                    icon: Icons.alt_route_rounded,
                    background: AppColors.jadeSoft,
                    foreground: AppColors.jade,
                    fontSize: 11.2,
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 11),
          if (conflicts.isEmpty)
            const InfoNote(
              text: '未发现示例库收录的相反 / 十九畏组合；示例库禁忌清单不完整，请另行核对权威资料。',
              color: AppColors.jadeSoft,
              iconColor: AppColors.jade,
              icon: Icons.verified_user_outlined,
              padding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            )
          else
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: AppColors.dangerSoft, borderRadius: BorderRadius.circular(11)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.gpp_maybe_outlined, size: 17, color: AppColors.danger),
                      const SizedBox(width: 6),
                      Text('方中配伍提示', style: sansStyle(size: 12.3, weight: FontWeight.w700, color: AppColors.danger, height: 1.4)),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    conflicts.map((c) => '${c.a} × ${c.b}：${c.rel}').join('\n'),
                    style: sansStyle(size: 12.3, color: AppColors.danger, weight: FontWeight.w600, height: 1.65),
                  ),
                  const SizedBox(height: 3),
                  Text('示例库提示，不代替完整禁忌核对；如无明确把握，请勿使用此组合。', style: sansStyle(size: 11.3, color: AppColors.danger, height: 1.55)),
                ],
              ),
            ),
          if (base != null) ...[
            const SizedBox(height: 11),
            Container(
              padding: const EdgeInsets.fromLTRB(11, 10, 8, 10),
              decoration: BoxDecoration(color: AppColors.paper, borderRadius: BorderRadius.circular(11), border: Border.all(color: AppColors.lineSoft)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('底方参考 · ${base.name}', style: serifStyle(size: 16, height: 1.35)),
                  if (base.functionText != null && base.functionText!.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text('功用：${base.functionText!}', style: sansStyle(size: 11.8, color: AppColors.textSoft, height: 1.6)),
                  ],
                  if (base.indicationText != null && base.indicationText!.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text('主治：${base.indicationText!}', maxLines: 3, overflow: TextOverflow.ellipsis, style: sansStyle(size: 11.5, color: AppColors.textMuted, height: 1.6)),
                  ],
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: _openBaseReader,
                      style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2), minimumSize: const Size(0, 30)),
                      icon: const Icon(Icons.menu_book_rounded, size: 15),
                      label: Text('读原方：${base.name}', style: const TextStyle(fontSize: 11.8)),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 10),
          const InfoNote(
            text: '“寒凉/温热/平”是按药味数简单计数，不是方剂整体寒热定性；功用与主治仍以辨证为准。',
            color: AppColors.amberSoft,
            iconColor: AppColors.amber,
            padding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Dialogs
// ---------------------------------------------------------------------------

class _BaseFormulaPicker extends StatefulWidget {
  const _BaseFormulaPicker({required this.formulas});
  final List<FormulaData> formulas;

  @override
  State<_BaseFormulaPicker> createState() => _BaseFormulaPickerState();
}

class _BaseFormulaPickerState extends State<_BaseFormulaPicker> {
  String _query = '';

  List<FormulaData> get _filtered {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return widget.formulas.where((f) => f.isBuiltin).toList();
    return widget.formulas.where((f) {
      if (!f.isBuiltin) return false;
      return [f.name, f.source ?? '', f.category ?? '', f.functionText ?? '', ...f.items.map((e) => e.herbName)]
          .join(' ')
          .toLowerCase()
          .contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final list = _filtered;
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      backgroundColor: AppColors.paperLight,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 580, maxHeight: MediaQuery.sizeOf(context).height * 0.8),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(child: Text('选一首底方', style: serifStyle(size: 22, height: 1.35))),
                  IconButton(tooltip: '关闭', onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.close_rounded)),
                ],
              ),
              Text('内置 ${widget.formulas.length} 首常用方（经典常用方 + 现代研制方），以教材/说明书参考量呈列；取用后可自由加减。', style: sansStyle(size: 12, color: AppColors.textMuted, height: 1.5)),
              const SizedBox(height: 10),
              TextField(
                autofocus: true,
                onChanged: (v) => setState(() => _query = v),
                style: sansStyle(size: 13.5),
                decoration: const InputDecoration(hintText: '搜方名、功用、组成…', prefixIcon: Icon(Icons.search_rounded, size: 20)),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: list.isEmpty
                    ? const EmptyPane(icon: Icons.menu_book_outlined, title: '没有找到底方', message: '换一个关键词试试，比如“逍遥”“小柴胡”“失眠”。')
                    : ListView.separated(
                        itemCount: list.length,
                        separatorBuilder: (_, _) => const Divider(height: 1, color: AppColors.lineSoft),
                        itemBuilder: (_, i) {
                          final f = list[i];
                          return InkWell(
                            onTap: () => Navigator.of(context).pop(f),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 2),
                              child: Row(
                                children: [
                                  Container(
                                    width: 38,
                                    height: 38,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(color: AppColors.inkMist, borderRadius: BorderRadius.circular(11)),
                                    child: Text(f.name.characters.first, style: serifStyle(size: 19, color: AppColors.ink, height: 1.1)),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Wrap(
                                          spacing: 7,
                                          runSpacing: 2,
                                          crossAxisAlignment: WrapCrossAlignment.center,
                                          children: [
                                            Text(f.name, style: serifStyle(size: 17.5, height: 1.3)),
                                            Text('${f.items.length} 味', style: sansStyle(size: 11.3, color: AppColors.textMuted)),
                                          ],
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          [if (f.source != null) f.source!, if (f.category != null) f.category!].join(' · '),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: sansStyle(size: 11.2, color: AppColors.textMuted, height: 1.5),
                                        ),
                                        if (f.functionText != null) ...[
                                          const SizedBox(height: 2),
                                          Text(f.functionText!, maxLines: 2, overflow: TextOverflow.ellipsis, style: sansStyle(size: 12, color: AppColors.textSoft, height: 1.5)),
                                        ],
                                      ],
                                    ),
                                  ),
                                  const Icon(Icons.chevron_right_rounded, size: 19, color: AppColors.textFaint),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SaveFormulaDialog extends StatefulWidget {
  const _SaveFormulaDialog({required this.initialName, required this.editing});
  final String initialName;
  final bool editing;

  @override
  State<_SaveFormulaDialog> createState() => _SaveFormulaDialogState();
}

class _SaveFormulaDialogState extends State<_SaveFormulaDialog> {
  late final TextEditingController _name = TextEditingController(text: widget.initialName);
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _submit() {
    final value = _name.text.trim();
    if (value.isEmpty) {
      setState(() => _error = '给这首方起个名字');
      return;
    }
    Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.editing ? '保存修改' : '存为我的方', style: serifStyle(size: 21)),
      content: SizedBox(
        width: 390,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('会保存当前组成、每味药的剂量 / 角色与备注；之后可在「读方 · 我的方」里继续读或编辑。', style: sansStyle(size: 12.3, color: AppColors.textMuted, height: 1.65)),
            const SizedBox(height: 12),
            TextField(
              controller: _name,
              autofocus: true,
              onSubmitted: (_) => _submit(),
              style: sansStyle(size: 14),
              decoration: InputDecoration(labelText: '方名', errorText: _error),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('取消')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.ink, foregroundColor: AppColors.paperLight, padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13)),
          onPressed: _submit,
          child: Text(widget.editing ? '保存修改' : '保存'),
        ),
      ],
    );
  }
}

class _ItemEditDialog extends StatefulWidget {
  const _ItemEditDialog({required this.herbName, required this.role, required this.dose, required this.note});
  final String herbName;
  final String role;
  final String dose;
  final String note;

  @override
  State<_ItemEditDialog> createState() => _ItemEditDialogState();
}

class _ItemEditDialogState extends State<_ItemEditDialog> {
  late String _role = widget.role;
  late final TextEditingController _dose = TextEditingController(text: widget.dose);
  late final TextEditingController _note = TextEditingController(text: widget.note);

  @override
  void dispose() {
    _dose.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('调整 · ${widget.herbName}', style: serifStyle(size: 21)),
      content: SizedBox(
        width: 390,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DropdownButtonFormField<String>(
                initialValue: _role,
                isExpanded: true,
                decoration: const InputDecoration(labelText: '在方中的角色'),
                items: [for (final e in kFormulaRoles.entries) DropdownMenuItem(value: e.key, child: Text('${e.value}（${e.key == 'add' ? '加味 / 备用' : e.value}）'))],
                onChanged: (v) {
                  if (v != null) setState(() => _role = v);
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _dose,
                style: sansStyle(size: 14),
                decoration: const InputDecoration(labelText: '参考用量 / 用法（可留空）', hintText: '例如 9g，或 6g（先煎）'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _note,
                style: sansStyle(size: 14),
                decoration: const InputDecoration(labelText: '备注（可留空）', hintText: '例如 后下、先煎、炙用、个人思路'),
              ),
              const SizedBox(height: 8),
              Text('用量与角色会随「我的方」保存；请勿把参考量直接当作处方量。', style: sansStyle(size: 11.3, color: AppColors.textMuted, height: 1.55)),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('取消')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.ink, foregroundColor: AppColors.paperLight, padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13)),
          onPressed: () => Navigator.of(context).pop(_ItemEditResult(_role, _dose.text.trim(), _note.text.trim())),
          child: const Text('应用'),
        ),
      ],
    );
  }
}
