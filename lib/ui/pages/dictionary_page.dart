import 'package:material_ui/material_ui.dart';

import '../../app_state.dart';
import '../../data/catalog.dart';
import '../../data/models.dart';
import '../../data/repository.dart';
import '../palette.dart';
import '../theme.dart';
import '../widgets/common.dart';

enum _DictKind { tag, effect, bingji }

class DictionaryPage extends StatefulWidget {
  const DictionaryPage({super.key});

  @override
  State<DictionaryPage> createState() => _DictionaryPageState();
}

class _DictionaryPageState extends State<DictionaryPage> {
  late String _tab;
  List<DictEntry> _tags = [];
  List<DictEntry> _effects = [];
  List<DictEntry> _bingji = [];
  List<RefEntry> _refs = [];
  List<Map<String, String>> _meridians = [];
  bool _ready = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _tab = appState.dictionaryTab;
    _load();
  }

  Future<void> _load() async {
    try {
      final tagsFuture = appState.repo.tagDict();
      final effectsFuture = appState.repo.effectDict();
      final bingjiFuture = appState.repo.bingjiDict();
      final refsFuture = appState.repo.refs();
      final meridiansFuture = appState.repo.meridianMap();
      final tags = await tagsFuture;
      final effects = await effectsFuture;
      final bingji = await bingjiFuture;
      final refs = await refsFuture;
      final meridians = await meridiansFuture;
      if (!mounted) return;
      setState(() {
        _tags = tags;
        _effects = effects;
        _bingji = bingji;
        _refs = refs;
        _meridians = meridians;
        _ready = true;
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _ready = true;
      });
    }
  }

  void _setTab(String tab) {
    if (_tab == tab) return;
    appState.dictionaryTab = tab;
    setState(() => _tab = tab);
  }

  Future<void> _editTag([DictEntry? entry, String? cat]) async {
    final changed = await showDialog<bool>(
      context: context,
      builder: (_) => _DictEditDialog(
        kind: _DictKind.tag,
        entry: entry,
        initialCat: cat ?? entry?.cat ?? 'qi',
        existingCats: const [],
      ),
    );
    if (changed == true && mounted) appState.bumpData();
  }

  Future<void> _editEffect([DictEntry? entry]) async {
    final cats = uniqueStrings(_effects.map((e) => e.cat));
    final changed = await showDialog<bool>(
      context: context,
      builder: (_) => _DictEditDialog(
        kind: _DictKind.effect,
        entry: entry,
        initialCat: entry?.cat ?? (cats.isNotEmpty ? cats.first : '清热'),
        existingCats: cats,
      ),
    );
    if (changed == true && mounted) appState.bumpData();
  }

  Future<void> _editBingji([DictEntry? entry]) async {
    final cats = uniqueStrings(_bingji.map((b) => b.cat));
    final changed = await showDialog<bool>(
      context: context,
      builder: (_) => _DictEditDialog(
        kind: _DictKind.bingji,
        entry: entry,
        initialCat: entry?.cat ?? (cats.isNotEmpty ? cats.first : '郁'),
        existingCats: cats,
      ),
    );
    if (changed == true && mounted) appState.bumpData();
  }

  Future<void> _editRef([RefEntry? entry]) async {
    final changed = await showDialog<bool>(context: context, builder: (_) => _RefEditDialog(entry: entry));
    if (changed == true && mounted) appState.bumpData();
  }

  Future<void> _resetDemo() async {
    final ok = await showConfirmDialog(
      context,
      title: '恢复内置示例库？',
      message: '这会清空当前所有药材、证据、关系、自定义字典、文献和你保存的「我的方」，再重新载入内置示例（447 条药材 + 118 首底方 + 51 条方剂派生边）。你手动录入或修改的内容将全部丢失，且不可撤销。',
      confirmLabel: '清空并恢复示例库',
      danger: true,
    );
    if (!ok || !mounted) return;
    try {
      await appState.repo.resetDemoData();
      appState.dictionaryTab = 'tags';
      if (mounted) showSnack(context, '已恢复内置示例库');
      appState.bumpData();
    } catch (error) {
      if (mounted) showSnack(context, error.toString(), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) return const LoadingPane(message: '正在翻阅文献与码表…');
    if (_error != null && _tags.isEmpty) return ErrorPane(message: _error!, onRetry: _load);
    return Padding(
      padding: pagePadding(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PageHeader(
            kicker: '文献与字典 · DICTIONARY & SOURCES',
            title: '文献与字典',
            subtitle: '码表让筛选精确，出处让结论可追溯。这里维护药性、功效、病机、经脉映射与文献；被药材证据引用的词条受外键保护，不能直接删除。',
            action: OutlinedButton.icon(
              onPressed: _resetDemo,
              icon: const Icon(Icons.restore_rounded, size: 17),
              label: const Text('恢复示例库'),
            ),
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _tabPill('tags', '药性码表', _tags.length, AppColors.jade),
              _tabPill('effects', '功效码表', _effects.length, AppColors.cinnabar),
              _tabPill('bingji', '病机码表', _bingji.length, AppColors.blue),
              _tabPill('refs', '文献出处', _refs.length, AppColors.amber),
              _tabPill('meridians', '经脉映射', _meridians.length, AppColors.plum),
            ],
          ),
          const SizedBox(height: 14),
          Expanded(child: _buildTab()),
        ],
      ),
    );
  }

  Widget _tabPill(String key, String label, int count, Color accent) {
    return FilterPill(
      label: '$label · $count',
      selected: _tab == key,
      accent: AppColors.ink,
      onTap: () => _setTab(key),
    );
  }

  Widget _buildTab() {
    switch (_tab) {
      case 'effects':
        return _buildDictList(
          entries: _effects,
          intro: '功效码表按大类归类，检索时既可按大类（如“清热”）粗筛，也可精确到短语（如“清热燥湿”）。新增词条不会自动关联任何药材，需要到药材详情里添加功效证据。',
          addLabel: '添加功效词条',
          onAdd: () => _editEffect(),
          onEdit: _editEffect,
          accentOf: effectAccent,
          catOrder: kEffectCategoryOrder,
          catLabel: (c) => c,
        );
      case 'bingji':
        return _buildDictList(
          entries: _bingji,
          intro: '病机是病理状态，既不是定位也不是功效。类别先按“郁、滞、堵、湿、痰、瘀、积”组织；新增病机时也可填写新的类别。一个病机词条被引用时不能删除。',
          addLabel: '添加病机词条',
          onAdd: () => _editBingji(),
          onEdit: _editBingji,
          accentOf: (_) => AppColors.blue,
          catOrder: const ['郁', '滞', '堵', '湿', '痰', '瘀', '积'],
          catLabel: (c) => '$c 类病机',
        );
      case 'refs':
        return _buildRefs();
      case 'meridians':
        return _buildMeridians();
      default:
        return _buildDictList(
          entries: _tags,
          intro: '14 类药性枚举在此维护。四气、五味、毒性是基础；走守、刚柔、燥润等是可选扩展。新增标签后，还要在药材详情的“药性证据”里关联并附出处，才能参与筛选。',
          addLabel: '添加药性词条',
          onAdd: () => _editTag(),
          onEdit: _editTag,
          accentOf: tagAccent,
          catOrder: kTagCategoryOrder,
          catLabel: (c) => '${tagCategoryLabel(c)} · $c',
        );
    }
  }

  Widget _buildDictList({
    required List<DictEntry> entries,
    required String intro,
    required String addLabel,
    required VoidCallback onAdd,
    required Future<void> Function(DictEntry) onEdit,
    required Color Function(String) accentOf,
    required List<String> catOrder,
    required String Function(String) catLabel,
  }) {
    final cats = uniqueStrings(entries.map((e) => e.cat)).toList();
    cats.sort((a, b) {
      final ia = catOrder.indexOf(a);
      final ib = catOrder.indexOf(b);
      if (ia == -1 && ib == -1) return a.compareTo(b);
      if (ia == -1) return 1;
      if (ib == -1) return -1;
      return ia.compareTo(ib);
    });
    return ListView(
      padding: const EdgeInsets.only(bottom: 18),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1180),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                InfoNote(text: intro, color: AppColors.jadeSoft, iconColor: AppColors.jade),
                const SizedBox(height: 11),
                Align(
                  alignment: Alignment.centerRight,
                  child: ElevatedButton.icon(
                    onPressed: onAdd,
                    style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12)),
                    icon: const Icon(Icons.add_rounded, size: 17),
                    label: Text(addLabel),
                  ),
                ),
                const SizedBox(height: 6),
                for (final cat in cats) ...[
                  PaperCard(
                    padding: const EdgeInsets.fromLTRB(18, 16, 18, 17),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Container(width: 4, height: 17, decoration: BoxDecoration(color: accentOf(cat), borderRadius: BorderRadius.circular(2))),
                            const SizedBox(width: 9),
                            Expanded(child: Text(catLabel(cat), style: serifStyle(size: 17.5, height: 1.35))),
                            TagBadge(
                              label: '${entries.where((e) => e.cat == cat).length} 条',
                              background: accentOf(cat).withValues(alpha: 0.10),
                              foreground: accentOf(cat),
                              fontSize: 11,
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            ),
                          ],
                        ),
                        const SizedBox(height: 11),
                        Wrap(
                          spacing: 7,
                          runSpacing: 7,
                          children: [
                            for (final e in entries.where((e) => e.cat == cat))
                              _DictChip(entry: e, accent: accentOf(cat), onTap: () => onEdit(e)),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 11),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRefs() {
    return ListView(
      padding: const EdgeInsets.only(bottom: 18),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1180),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const InfoNote(
                  text: '文献出处（ref）被药性标签、定位、功效、引导与药对关系共同引用。内置的 4 条文献多为“示例整理”，请勿把它们当作逐字原文；正式使用请自行录入可核对的出处。',
                  color: AppColors.amberSoft,
                  iconColor: AppColors.amber,
                ),
                const SizedBox(height: 11),
                Align(
                  alignment: Alignment.centerRight,
                  child: ElevatedButton.icon(
                    onPressed: () => _editRef(),
                    style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12)),
                    icon: const Icon(Icons.add_rounded, size: 17),
                    label: const Text('添加文献'),
                  ),
                ),
                const SizedBox(height: 6),
                for (final r in _refs) ...[
                  PaperCard(
                    onTap: () => _editRef(r),
                    padding: const EdgeInsets.fromLTRB(16, 15, 12, 15),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(color: AppColors.inkMist, borderRadius: BorderRadius.circular(10)),
                          child: Text('${r.id}', style: serifStyle(size: 15, color: AppColors.ink, height: 1.1)),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(r.title, style: serifStyle(size: 17, height: 1.55)),
                              const SizedBox(height: 3),
                              Text(
                                [if (r.author != null && r.author!.isNotEmpty) r.author!, if (r.era != null && r.era!.isNotEmpty) '（${r.era}）'].join(),
                                style: sansStyle(size: 12, color: AppColors.textMuted, height: 1.5),
                              ),
                              if (r.note != null && r.note!.isNotEmpty) ...[
                                const SizedBox(height: 5),
                                Text(r.note!, style: sansStyle(size: 12.3, color: AppColors.textSoft, height: 1.7)),
                              ],
                              const SizedBox(height: 7),
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  TagBadge(
                                    label: r.usage == 0 ? '暂未被引用' : '被引用 ${r.usage} 处',
                                    background: r.usage == 0 ? AppColors.paperDark : AppColors.jadeSoft,
                                    foreground: r.usage == 0 ? AppColors.textMuted : AppColors.jade,
                                    fontSize: 11,
                                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                  ),
                                  Text('点击编辑或删除', style: sansStyle(size: 11, color: AppColors.textFaint)),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const Padding(
                          padding: EdgeInsets.only(top: 6, right: 3),
                          child: Icon(Icons.edit_outlined, size: 17, color: AppColors.textFaint),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMeridians() {
    final entries = _meridians.isNotEmpty
        ? _meridians
        : [for (final e in kMeridianByOrgan.entries) {'zangfu': e.key, 'meridian': e.value}];
    return ListView(
      padding: const EdgeInsets.only(bottom: 18),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1180),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const InfoNote(
                  text: '“脏腑”与“经脉”共用同一套 jingluo 坐标，只存一份归经数据；经脉全称由 meridian_map 映射，视图 v_meridian 供按经脉名查询。注意：“三焦经”是手少阳三焦经，与上焦 / 中焦 / 下焦的辨证坐标不是一回事。',
                  color: AppColors.jadeSoft,
                  iconColor: AppColors.jade,
                ),
                const SizedBox(height: 12),
                PaperCard(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SectionTitle(title: '十二经脉映射', subtitle: 'meridian_map · 由 v_meridian 视图关联显示', trailing: TagBadge(label: '${entries.length} 条', background: AppColors.plumSoft, foreground: AppColors.plum, fontSize: 11)),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          for (final e in entries)
                            Container(
                              constraints: const BoxConstraints(minWidth: 230),
                              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
                              decoration: BoxDecoration(color: AppColors.paper, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.lineSoft)),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  SizedBox(
                                    width: 58,
                                    child: Text(e['zangfu'] ?? '', style: serifStyle(size: 19, color: AppColors.ink, height: 1.3)),
                                  ),
                                  const Padding(
                                    padding: EdgeInsets.symmetric(horizontal: 7),
                                    child: Icon(Icons.arrow_forward_rounded, size: 14, color: AppColors.textFaint),
                                  ),
                                  Text(e['meridian'] ?? '', style: sansStyle(size: 13, weight: FontWeight.w500, color: AppColors.textSoft, height: 1.4)),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                const InfoNote(
                  text: '示例库的药性、定位与功效都有明确“未收录 / 未确证”的语义：没有记录不等于“否”。整理数据时请保留这个区别。',
                  color: AppColors.inkMist,
                  iconColor: AppColors.ink,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _DictChip extends StatelessWidget {
  const _DictChip({required this.entry, required this.accent, required this.onTap});
  final DictEntry entry;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: '${entry.code} · ${entry.kind ?? 'enum'}\n点击编辑或删除',
      child: Material(
        color: AppColors.paper,
        borderRadius: BorderRadius.circular(10),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(11, 8, 9, 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(entry.label, style: sansStyle(size: 13.3, weight: FontWeight.w500, color: AppColors.text, height: 1.4)),
                const SizedBox(width: 7),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                  decoration: BoxDecoration(color: accent.withValues(alpha: 0.11), borderRadius: BorderRadius.circular(5)),
                  child: Text('${entry.usage}', style: sansStyle(size: 10.5, weight: FontWeight.w600, color: accent, height: 1.35)),
                ),
                const SizedBox(width: 5),
                const Icon(Icons.edit_outlined, size: 12.5, color: AppColors.textFaint),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Dictionary edit dialog
// -----------------------------------------------------------------------------

class _DictEditDialog extends StatefulWidget {
  const _DictEditDialog({required this.kind, this.entry, required this.initialCat, required this.existingCats});
  final _DictKind kind;
  final DictEntry? entry;
  final String initialCat;
  final List<String> existingCats;

  @override
  State<_DictEditDialog> createState() => _DictEditDialogState();
}

class _DictEditDialogState extends State<_DictEditDialog> {
  late final TextEditingController _label;
  late final TextEditingController _catText;
  late String _tagCat;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _label = TextEditingController(text: widget.entry?.label ?? '');
    _tagCat = widget.kind == _DictKind.tag
        ? (kTagCategoryOrder.contains(widget.initialCat) ? widget.initialCat : 'qi')
        : widget.initialCat;
    _catText = TextEditingController(text: widget.initialCat);
  }

  @override
  void dispose() {
    _label.dispose();
    _catText.dispose();
    super.dispose();
  }

  String get _singular => switch (widget.kind) {
        _DictKind.tag => '药性',
        _DictKind.effect => '功效',
        _DictKind.bingji => '病机',
      };

  Future<void> _save() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final label = _label.text.trim();
      if (label.isEmpty) throw RepositoryException('名称不能为空');
      if (widget.kind == _DictKind.tag) {
        if (widget.entry == null) {
          await appState.repo.addTagDict(cat: _tagCat, label: label);
        } else {
          await appState.repo.updateTagDict(widget.entry!.code, cat: _tagCat, label: label);
        }
      } else {
        final cat = _catText.text.trim();
        if (cat.isEmpty) throw RepositoryException('类别不能为空');
        if (widget.kind == _DictKind.effect) {
          if (widget.entry == null) {
            await appState.repo.addEffectDict(cat: cat, label: label);
          } else {
            await appState.repo.updateEffectDict(widget.entry!.code, cat: cat, label: label);
          }
        } else {
          if (widget.entry == null) {
            await appState.repo.addBingjiDict(cat: cat, label: label);
          } else {
            await appState.repo.updateBingjiDict(widget.entry!.code, cat: cat, label: label);
          }
        }
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = error is RepositoryException ? error.message : error.toString();
        });
      }
    }
  }

  Future<void> _delete() async {
    final entry = widget.entry;
    if (entry == null || _saving) return;
    final ok = await showConfirmDialog(
      context,
      title: '删除词条「${entry.label}」？',
      message: '该词条目前未被任何药材引用，删除不会影响已有证据。删除后不可撤销。',
      confirmLabel: '删除词条',
      danger: true,
    );
    if (!ok || !mounted) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      if (widget.kind == _DictKind.tag) {
        await appState.repo.deleteTagDict(entry.code);
      } else if (widget.kind == _DictKind.effect) {
        await appState.repo.deleteEffectDict(entry.code);
      } else {
        await appState.repo.deleteBingjiDict(entry.code);
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = error is RepositoryException ? error.message : error.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final entry = widget.entry;
    final editing = entry != null;
    final title = editing ? '编辑$_singular词条' : '添加$_singular词条';
    final canDelete = editing && entry.usage == 0;
    final Widget body;
    if (widget.kind == _DictKind.tag) {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _DLabel('药性类别（14 类枚举）'),
          DropdownButtonFormField<String>(
            initialValue: _tagCat,
            isExpanded: true,
            dropdownColor: AppColors.paperLight,
            borderRadius: BorderRadius.circular(14),
            items: [
              for (final c in kTagCategoryOrder) DropdownMenuItem(value: c, child: Text('${tagCategoryLabel(c)} · $c')),
            ],
            onChanged: (v) => setState(() => _tagCat = v ?? 'qi'),
          ),
          const _DGap(12),
          const _DLabel('取值名称'),
          TextField(controller: _label, autofocus: true, decoration: const InputDecoration(labelText: '例如：走而不守、燥、润'), onSubmitted: (_) => _save()),
        ],
      );
    } else {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _DLabel('类别'),
          TextField(controller: _catText, decoration: InputDecoration(labelText: '类别（可填现有类别或新类别）', hintText: widget.kind == _DictKind.effect ? '例如：清热、补虚' : '例如：郁、滞、湿、痰')),
          if (widget.existingCats.isNotEmpty) ...[
            const SizedBox(height: 7),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final c in widget.existingCats)
                  FilterPill(
                    label: c,
                    dense: true,
                    accent: AppColors.inkSoft,
                    selected: _catText.text.trim() == c,
                    onTap: () => setState(() {
                      _catText.text = c;
                    }),
                  ),
              ],
            ),
          ],
          const _DGap(12),
          const _DLabel('名称'),
          TextField(controller: _label, autofocus: true, decoration: const InputDecoration(labelText: '词条名称 *', hintText: '例如：清热燥湿、肝郁气滞'), onSubmitted: (_) => _save()),
        ],
      );
    }
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 520, maxHeight: MediaQuery.sizeOf(context).height * 0.9),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 18, 12, 13),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: serifStyle(size: 21, height: 1.35)),
                        const SizedBox(height: 4),
                        Text(
                          editing ? '编码 ${entry.code} 由系统生成并作为外键，不在此处修改。修改名称或类别会同步到所有显示位置。' : '保存后会得到系统生成的新编码；新增词条不会自动关联药材。',
                          style: sansStyle(size: 12.3, color: AppColors.textMuted, height: 1.6),
                        ),
                      ],
                    ),
                  ),
                  IconButton(tooltip: '关闭', onPressed: _saving ? null : () => Navigator.of(context).pop(false), icon: const Icon(Icons.close_rounded, size: 20, color: AppColors.textMuted)),
                ],
              ),
            ),
            const SoftDivider(),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(22, 16, 22, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                          decoration: BoxDecoration(color: AppColors.dangerSoft, borderRadius: BorderRadius.circular(10)),
                          child: Text(_error!, style: sansStyle(size: 12.3, color: AppColors.danger, height: 1.55)),
                        ),
                      ),
                    body,
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 10, 22, 18),
              child: editing && entry.usage > 0
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text('当前被引用 ${entry.usage} 处，暂不可删除；如需移除，请先在药材档案中处理对应证据。', style: sansStyle(size: 11.5, color: AppColors.textFaint, height: 1.55)),
                        const SizedBox(height: 10),
                        Align(
                          alignment: Alignment.centerRight,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              TextButton(onPressed: _saving ? null : () => Navigator.of(context).pop(false), child: const Text('取消')),
                              const SizedBox(width: 6),
                              _saveButton(),
                            ],
                          ),
                        ),
                      ],
                    )
                  : Row(
                      children: [
                        if (canDelete)
                          TextButton.icon(
                            onPressed: _saving ? null : _delete,
                            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
                            icon: const Icon(Icons.delete_outline_rounded, size: 17),
                            label: const Text('删除词条'),
                          ),
                        const Spacer(),
                        TextButton(onPressed: _saving ? null : () => Navigator.of(context).pop(false), child: const Text('取消')),
                        const SizedBox(width: 6),
                        _saveButton(),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _saveButton() {
    return FilledButton(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.ink,
        foregroundColor: AppColors.paperLight,
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      onPressed: _saving ? null : _save,
      child: _saving
          ? const SizedBox(width: 17, height: 17, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.paperLight))
          : Text(widget.entry == null ? '添加词条' : '保存修改'),
    );
  }
}

class _DLabel extends StatelessWidget {
  const _DLabel(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6, top: 2),
        child: Text(text, style: sansStyle(size: 12.5, weight: FontWeight.w600, color: AppColors.textSoft)),
      );
}

class _DGap extends StatelessWidget {
  const _DGap(this.height);
  final double height;
  @override
  Widget build(BuildContext context) => SizedBox(height: height);
}

// -----------------------------------------------------------------------------
// Reference edit dialog
// -----------------------------------------------------------------------------

class _RefEditDialog extends StatefulWidget {
  const _RefEditDialog({this.entry});
  final RefEntry? entry;

  @override
  State<_RefEditDialog> createState() => _RefEditDialogState();
}

class _RefEditDialogState extends State<_RefEditDialog> {
  late final TextEditingController _title;
  late final TextEditingController _author;
  late final TextEditingController _era;
  late final TextEditingController _note;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final r = widget.entry;
    _title = TextEditingController(text: r?.title ?? '');
    _author = TextEditingController(text: r?.author ?? '');
    _era = TextEditingController(text: r?.era ?? '');
    _note = TextEditingController(text: r?.note ?? '');
  }

  @override
  void dispose() {
    for (final c in [_title, _author, _era, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      if (_title.text.trim().isEmpty) throw RepositoryException('文献标题不能为空');
      if (widget.entry == null) {
        await appState.repo.addRef(title: _title.text, author: _author.text, era: _era.text, note: _note.text);
      } else {
        await appState.repo.updateRef(widget.entry!.id, title: _title.text, author: _author.text, era: _era.text, note: _note.text);
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = error is RepositoryException ? error.message : error.toString();
        });
      }
    }
  }

  Future<void> _delete() async {
    final r = widget.entry;
    if (r == null || _saving) return;
    final ok = await showConfirmDialog(
      context,
      title: '删除文献「${r.title}」？',
      message: '这条文献目前未被任何记录引用，删除不会影响已有证据。删除后不可撤销。',
      confirmLabel: '删除文献',
      danger: true,
    );
    if (!ok || !mounted) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await appState.repo.deleteRef(r.id);
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = error is RepositoryException ? error.message : error.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.entry;
    final editing = r != null;
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 560, maxHeight: MediaQuery.sizeOf(context).height * 0.9),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 18, 12, 13),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(editing ? '编辑文献出处' : '添加文献出处', style: serifStyle(size: 21, height: 1.35)),
                        const SizedBox(height: 4),
                        Text(editing ? 'ref.id = ${r.id}。修改标题会同步显示在引用它的所有证据旁。' : '文献用于给每条证据一个可追溯的来源。请尽量写明版本与卷篇。', style: sansStyle(size: 12.3, color: AppColors.textMuted, height: 1.6)),
                      ],
                    ),
                  ),
                  IconButton(tooltip: '关闭', onPressed: _saving ? null : () => Navigator.of(context).pop(false), icon: const Icon(Icons.close_rounded, size: 20, color: AppColors.textMuted)),
                ],
              ),
            ),
            const SoftDivider(),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(22, 16, 22, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                          decoration: BoxDecoration(color: AppColors.dangerSoft, borderRadius: BorderRadius.circular(10)),
                          child: Text(_error!, style: sansStyle(size: 12.3, color: AppColors.danger, height: 1.55)),
                        ),
                      ),
                    TextField(controller: _title, autofocus: true, decoration: const InputDecoration(labelText: '文献标题 / 出处 *', hintText: '例如：《中药学》教材（第 X 版）'), onSubmitted: (_) => _save()),
                    const _DGap(12),
                    Row(
                      children: [
                        Expanded(child: TextField(controller: _author, decoration: const InputDecoration(labelText: '作者 / 编者', hintText: '例如：国家药典委员会'))),
                        const SizedBox(width: 10),
                        Expanded(child: TextField(controller: _era, decoration: const InputDecoration(labelText: '朝代 / 年份', hintText: '例如：2020'))),
                      ],
                    ),
                    const _DGap(12),
                    TextField(controller: _note, maxLines: 4, decoration: const InputDecoration(labelText: '备注（版本、卷篇、整理说明）', hintText: '示例数据请注明“示例整理、未逐条核对原典”等边界')),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 10, 22, 18),
              child: editing && r.usage > 0
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text('当前被引用 ${r.usage} 处，暂不可删除；如需移除，请先处理对应证据或改用其他出处。', style: sansStyle(size: 11.5, color: AppColors.textFaint, height: 1.55)),
                        const SizedBox(height: 10),
                        Align(
                          alignment: Alignment.centerRight,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              TextButton(onPressed: _saving ? null : () => Navigator.of(context).pop(false), child: const Text('取消')),
                              const SizedBox(width: 6),
                              _saveButton(editing),
                            ],
                          ),
                        ),
                      ],
                    )
                  : Row(
                      children: [
                        if (editing)
                          TextButton.icon(
                            onPressed: _saving ? null : _delete,
                            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
                            icon: const Icon(Icons.delete_outline_rounded, size: 17),
                            label: const Text('删除文献'),
                          ),
                        const Spacer(),
                        TextButton(onPressed: _saving ? null : () => Navigator.of(context).pop(false), child: const Text('取消')),
                        const SizedBox(width: 6),
                        _saveButton(editing),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _saveButton(bool editing) {
    return FilledButton(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.ink,
        foregroundColor: AppColors.paperLight,
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      onPressed: _saving ? null : _save,
      child: _saving
          ? const SizedBox(width: 17, height: 17, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.paperLight))
          : Text(editing ? '保存修改' : '添加文献'),
    );
  }
}
