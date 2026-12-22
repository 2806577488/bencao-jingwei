import 'package:material_ui/material_ui.dart';

import '../../app_state.dart';
import '../../data/catalog.dart';
import '../../data/models.dart';
import '../../data/repository.dart';
import '../theme.dart';
import '../widgets/common.dart';

// -----------------------------------------------------------------------------
// Public entry points
// -----------------------------------------------------------------------------

Future<int?> showHerbBasicDialog(BuildContext context, {HerbData? herb, HerbData? presetParent}) {
  return showDialog<int>(
    context: context,
    builder: (_) => _HerbBasicDialog(herb: herb, presetParent: presetParent),
  );
}

Future<bool> showProcDialog(BuildContext context, {required HerbData herb}) async {
  return await showDialog<bool>(context: context, builder: (_) => _ProcDialog(herb: herb)) ?? false;
}

Future<bool> showTagDialog(
  BuildContext context, {
  required HerbData herb,
  required List<DictEntry> tagDict,
  required List<RefEntry> refs,
}) async {
  return await showDialog<bool>(
        context: context,
        builder: (_) => _TagDialog(herb: herb, tagDict: tagDict, refs: refs),
      ) ??
      false;
}

Future<bool> showLocusDialog(BuildContext context, {required HerbData herb, required List<RefEntry> refs}) async {
  return await showDialog<bool>(context: context, builder: (_) => _LocusDialog(herb: herb, refs: refs)) ?? false;
}

Future<bool> showEffectDialog(
  BuildContext context, {
  required HerbData herb,
  required List<DictEntry> effectDict,
  required List<RefEntry> refs,
}) async {
  return await showDialog<bool>(
        context: context,
        builder: (_) => _EffectDialog(herb: herb, effectDict: effectDict, refs: refs),
      ) ??
      false;
}

Future<bool> showGuidingDialog(BuildContext context, {required HerbData herb, required List<RefEntry> refs}) async {
  return await showDialog<bool>(context: context, builder: (_) => _GuidingDialog(herb: herb, refs: refs)) ?? false;
}

Future<bool> showBingjiDialog(
  BuildContext context, {
  required HerbData herb,
  required List<DictEntry> bingjiDict,
}) async {
  return await showDialog<bool>(context: context, builder: (_) => _BingjiDialog(herb: herb, bingjiDict: bingjiDict)) ?? false;
}

Future<bool> showRelationDialog(
  BuildContext context, {
  required HerbData herb,
  required List<HerbData> allHerbs,
  required List<RefEntry> refs,
}) async {
  return await showDialog<bool>(
        context: context,
        builder: (_) => _RelationDialog(herb: herb, allHerbs: allHerbs, refs: refs),
      ) ??
      false;
}

// -----------------------------------------------------------------------------
// Shared scaffolding
// -----------------------------------------------------------------------------

Future<void> _dismiss(BuildContext context) async {
  Navigator.of(context).pop();
}

Widget _dialogFrame(
  BuildContext context, {
  required String title,
  required String subtitle,
  required Widget body,
  required Widget footer,
}) {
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
                      Text(title, style: serifStyle(size: 21, height: 1.35)),
                      const SizedBox(height: 4),
                      Text(subtitle, style: sansStyle(size: 12.3, color: AppColors.textMuted, height: 1.6)),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: '关闭',
                  onPressed: () => _dismiss(context),
                  icon: const Icon(Icons.close_rounded, size: 20, color: AppColors.textMuted),
                ),
              ],
            ),
          ),
          const SoftDivider(),
          Flexible(child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(22, 16, 22, 8), child: body)),
          Padding(padding: const EdgeInsets.fromLTRB(22, 10, 22, 18), child: footer),
        ],
      ),
    ),
  );
}

Widget _label(String text, {String? hint}) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 6, top: 2),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text(text, style: sansStyle(size: 12.5, weight: FontWeight.w600, color: AppColors.textSoft)),
        if (hint != null) ...[
          const SizedBox(width: 7),
          Expanded(child: Text(hint, style: sansStyle(size: 11, color: AppColors.textFaint, height: 1.45))),
        ],
      ],
    ),
  );
}

Widget _gap([double height = 13]) => SizedBox(height: height);

Widget _errorBox(String? error) {
  if (error == null) return const SizedBox.shrink();
  return Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(color: AppColors.dangerSoft, borderRadius: BorderRadius.circular(10)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(padding: EdgeInsets.only(top: 1), child: Icon(Icons.error_outline_rounded, size: 15, color: AppColors.danger)),
          const SizedBox(width: 7),
          Expanded(child: Text(error, style: sansStyle(size: 12.3, color: AppColors.danger, height: 1.55))),
        ],
      ),
    ),
  );
}

Widget _dialogActions(
  BuildContext context, {
  required bool saving,
  required VoidCallback onSave,
  String saveLabel = '保存',
}) {
  return Row(
    mainAxisAlignment: MainAxisAlignment.end,
    children: [
      TextButton(onPressed: saving ? null : () => _dismiss(context), child: const Text('取消')),
      const SizedBox(width: 6),
      FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.ink,
          foregroundColor: AppColors.paperLight,
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        onPressed: saving ? null : onSave,
        child: saving
            ? const SizedBox(width: 17, height: 17, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.paperLight))
            : Text(saveLabel),
      ),
    ],
  );
}

Widget _procDropdown(List<ProcInfo> procs, int value, ValueChanged<int> onChanged) {
  return DropdownButtonFormField<int>(
    initialValue: value,
    isExpanded: true,
    dropdownColor: AppColors.paperLight,
    borderRadius: BorderRadius.circular(14),
    icon: const Icon(Icons.keyboard_arrow_down_rounded, color: AppColors.textMuted),
    decoration: const InputDecoration(labelText: '炮制品维度（可选）'),
    items: [
      const DropdownMenuItem(value: 0, child: Text('药材整体 / 不分炮制')),
      for (final p in procs) DropdownMenuItem(value: p.id, child: Text(p.name)),
    ],
    onChanged: (v) => onChanged(v ?? 0),
  );
}

Widget _refDropdown(List<RefEntry> refs, int value, ValueChanged<int> onChanged) {
  return DropdownButtonFormField<int>(
    initialValue: value,
    isExpanded: true,
    dropdownColor: AppColors.paperLight,
    borderRadius: BorderRadius.circular(14),
    icon: const Icon(Icons.keyboard_arrow_down_rounded, color: AppColors.textMuted),
    decoration: const InputDecoration(labelText: '文献出处（可选）'),
    items: [
      const DropdownMenuItem(value: 0, child: Text('暂不指定出处')),
      for (final r in refs) DropdownMenuItem(value: r.id, child: Text('${r.id}. ${r.title}', maxLines: 1, overflow: TextOverflow.ellipsis)),
    ],
    onChanged: (v) => onChanged(v ?? 0),
  );
}

Widget _confDropdown(String value, ValueChanged<String> onChanged) {
  return DropdownButtonFormField<String>(
    initialValue: value,
    isExpanded: true,
    dropdownColor: AppColors.paperLight,
    borderRadius: BorderRadius.circular(14),
    icon: const Icon(Icons.keyboard_arrow_down_rounded, color: AppColors.textMuted),
    decoration: const InputDecoration(labelText: '置信度（可选）'),
    items: const [
      DropdownMenuItem(value: '', child: Text('未指定')),
      DropdownMenuItem(value: 'high', child: Text('高 · 有明确原文支持')),
      DropdownMenuItem(value: 'mid', child: Text('中 · 文献通行表述')),
      DropdownMenuItem(value: 'low', child: Text('低 · 示例/推断，待核原文')),
    ],
    onChanged: (v) => onChanged(v ?? ''),
  );
}

Widget _lvDropdown(int value, ValueChanged<int> onChanged, {String labelText = '强度 / 权重'}) {
  return DropdownButtonFormField<int>(
    initialValue: value,
    isExpanded: true,
    dropdownColor: AppColors.paperLight,
    borderRadius: BorderRadius.circular(14),
    icon: const Icon(Icons.keyboard_arrow_down_rounded, color: AppColors.textMuted),
    decoration: InputDecoration(labelText: labelText),
    items: const [
      DropdownMenuItem(value: 0, child: Text('0 · 未分级')),
      DropdownMenuItem(value: 1, child: Text('1 · 兼用')),
      DropdownMenuItem(value: 2, child: Text('2 · 常用')),
      DropdownMenuItem(value: 3, child: Text('3 · 主用')),
    ],
    onChanged: (v) => onChanged(v ?? 0),
  );
}

String _cleanError(Object error) => error is RepositoryException ? error.message : error.toString();

// -----------------------------------------------------------------------------
// Herb basic info
// -----------------------------------------------------------------------------

class _HerbBasicDialog extends StatefulWidget {
  const _HerbBasicDialog({this.herb, this.presetParent});
  final HerbData? herb;
  final HerbData? presetParent;

  @override
  State<_HerbBasicDialog> createState() => _HerbBasicDialogState();
}

class _HerbBasicDialogState extends State<_HerbBasicDialog> {
  late final TextEditingController _name;
  late final TextEditingController _latin;
  late final TextEditingController _family;
  late final TextEditingController _part;
  late final TextEditingController _aliases;
  late final TextEditingController _effectRaw;
  late final TextEditingController _indicationRaw;
  late final TextEditingController _variantNote;
  List<HerbData> _parents = [];
  String _variantKind = 'base';
  int? _parentId;
  late int _isGuide;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final h = widget.herb;
    _name = TextEditingController(text: h?.nameCn ?? '');
    _latin = TextEditingController(text: h?.latin ?? '');
    _family = TextEditingController(text: h?.family ?? '');
    _part = TextEditingController(text: h?.part ?? '');
    _aliases = TextEditingController(text: h?.aliases.join('、') ?? '');
    _effectRaw = TextEditingController(text: h?.effectRaw ?? '');
    _indicationRaw = TextEditingController(text: h?.indicationRaw ?? '');
    _variantKind = h?.variantKind ?? (widget.presetParent != null ? 'processed' : 'base');
    _parentId = h?.parentId ?? widget.presetParent?.id;
    _variantNote = TextEditingController(text: h?.variantNote ?? '');
    if (widget.presetParent != null) _parents = [widget.presetParent!];
    _isGuide = h?.isGuide == null ? -1 : h!.isGuide!;
    _loadParents();
  }

  Future<void> _loadParents() async {
    try {
      final all = await appState.repo.allHerbs();
      if (!mounted) return;
      setState(() {
        _parents = all.where((p) => p.id != widget.herb?.id).toList();
        if (_parentId != null && !_parents.any((p) => p.id == _parentId)) {
          final preset = widget.presetParent;
          if (preset != null && preset.id == _parentId) _parents.add(preset);
        }
      });
    } catch (_) {
      // The dialog can still be saved without the optional parent list; the
      // repository reports real persistence errors.
    }
  }

  @override
  void dispose() {
    for (final c in [_name, _latin, _family, _part, _aliases, _effectRaw, _indicationRaw, _variantNote]) {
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
      if (_variantKind != 'base' && _parentId == null) {
        setState(() {
          _saving = false;
          _error = '请选择同组归属药材：炮制品归到原药材，地域/品种归到同组对照药材。';
        });
        return;
      }
      final input = HerbBasicInput(
        nameCn: _name.text,
        latin: _latin.text,
        family: _family.text,
        part: _part.text,
        aliases: _aliases.text.split(RegExp(r'[,，、;；\n]')),
        isGuide: _isGuide == -1 ? null : _isGuide,
        effectRaw: _effectRaw.text,
        indicationRaw: _indicationRaw.text,
        parentId: _variantKind == 'base' ? null : _parentId,
        variantKind: _variantKind,
        variantNote: _variantKind == 'base' ? null : _variantNote.text,
      );
      final int id;
      if (widget.herb == null) {
        id = await appState.repo.createHerb(input);
      } else {
        await appState.repo.updateHerb(widget.herb!.id, input);
        id = widget.herb!.id;
      }
      appState.bumpData();
      if (mounted) Navigator.of(context).pop(id);
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = _cleanError(error);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.herb != null;
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _errorBox(_error),
        TextField(controller: _name, decoration: const InputDecoration(labelText: '药材正名 *', hintText: '例如：黄芩'), textInputAction: TextInputAction.next),
        _gap(12),
        TextField(controller: _latin, decoration: const InputDecoration(labelText: '拉丁学名', hintText: '例如：Scutellaria baicalensis Georgi'), textInputAction: TextInputAction.next),
        _gap(12),
        Row(
          children: [
            Expanded(child: TextField(controller: _family, decoration: const InputDecoration(labelText: '科属', hintText: '例如：唇形科'))),
            const SizedBox(width: 10),
            Expanded(child: TextField(controller: _part, decoration: const InputDecoration(labelText: '药用部位', hintText: '例如：根'))),
          ],
        ),
        _gap(12),
        TextField(controller: _aliases, decoration: const InputDecoration(labelText: '别名', hintText: '用顿号或逗号分隔，例如：枯芩、条芩')),
        _gap(12),
        Text('分组与分列（炮制品 / 地域、品种）', style: sansStyle(size: 12.5, weight: FontWeight.w600, color: AppColors.textSoft)),
        const SizedBox(height: 5),
        Text(
          '炮制品和不同地域/基原品种各有自己的性味功效，建议建成独立药材并归到同组；这样在药材库、检索和配药台里都能单独选择。',
          style: sansStyle(size: 11.3, color: AppColors.textFaint, height: 1.55),
        ),
        _gap(10),
        DropdownButtonFormField<String>(
          key: ValueKey('variant_kind_$_variantKind'),
          initialValue: _variantKind,
          isExpanded: true,
          dropdownColor: AppColors.paperLight,
          borderRadius: BorderRadius.circular(14),
          icon: const Icon(Icons.keyboard_arrow_down_rounded, color: AppColors.textMuted),
          decoration: const InputDecoration(labelText: '条目类型'),
          items: const [
            DropdownMenuItem(value: 'base', child: Text('独立药材 / 本品（不归组）')),
            DropdownMenuItem(value: 'processed', child: Text('炮制品（同组归属到原药材）')),
            DropdownMenuItem(value: 'origin', child: Text('地域 / 品种（同组对照）')),
          ],
          onChanged: (v) => setState(() => _variantKind = v ?? 'base'),
        ),
        if (_variantKind != 'base') ...[
          _gap(12),
          DropdownButtonFormField<int>(
            key: ValueKey('variant_parent_${_parents.length}_${_parentId ?? 0}'),
            initialValue: _parents.any((p) => p.id == _parentId) ? _parentId : 0,
            isExpanded: true,
            dropdownColor: AppColors.paperLight,
            borderRadius: BorderRadius.circular(14),
            icon: const Icon(Icons.keyboard_arrow_down_rounded, color: AppColors.textMuted),
            decoration: const InputDecoration(labelText: '同组归属药材 *'),
            items: [
              const DropdownMenuItem(value: 0, child: Text('请选择（必选）')),
              for (final p in _parents)
                DropdownMenuItem(
                  value: p.id,
                  child: Text(
                    '${p.nameCn}${p.isVariant ? '（${p.variantKindLabel}）' : ''}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (v) => setState(() => _parentId = (v == null || v == 0) ? null : v),
          ),
          _gap(12),
          TextField(
            controller: _variantNote,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: '分列说明（与同组药材的功效差异）',
              hintText: '例如：蜜炙后偏润肺止咳，与麻黄发汗解表侧重不同；附出处。',
            ),
          ),
        ],
        _gap(12),
        DropdownButtonFormField<int>(
          initialValue: _isGuide,
          isExpanded: true,
          dropdownColor: AppColors.paperLight,
          borderRadius: BorderRadius.circular(14),
          icon: const Icon(Icons.keyboard_arrow_down_rounded, color: AppColors.textMuted),
          decoration: const InputDecoration(labelText: '引药粗筛标记 is_guide'),
          items: const [
            DropdownMenuItem(value: -1, child: Text('NULL · 未确证')),
            DropdownMenuItem(value: 0, child: Text('0 · 否')),
            DropdownMenuItem(value: 1, child: Text('1 · 有引经 / 使药记载')),
          ],
          onChanged: (v) => setState(() => _isGuide = v ?? -1),
        ),
        const SizedBox(height: 7),
        Text('“未确证”与“否”不同；具体引到哪里、以什么角色，请另录在“引导关系”里并附出处。', style: sansStyle(size: 11.3, color: AppColors.textFaint, height: 1.55)),
        _gap(14),
        TextField(controller: _effectRaw, maxLines: 3, decoration: const InputDecoration(labelText: '功效原文 / 整理文本', hintText: '保留整句，作为码表和全文检索的兜底')),
        _gap(12),
        TextField(controller: _indicationRaw, maxLines: 4, decoration: const InputDecoration(labelText: '主治原文 / 整理文本', hintText: '与归经、功效码分开保存')),
        _gap(6),
      ],
    );
    return _dialogFrame(
      context,
      title: editing ? '编辑药材基本信息' : '新增药材',
      subtitle: editing ? '修改后会保留其下已录入的炮制品、药性、定位、功效、引导与病机证据。' : '先建立药材主记录；保存后可继续在详情页添加性味归经、功效与证据。',
      body: body,
      footer: _dialogActions(context, saving: _saving, onSave: _save, saveLabel: editing ? '保存修改' : '创建并进入详情'),
    );
  }
}

// -----------------------------------------------------------------------------
// Processed products
// -----------------------------------------------------------------------------

class _ProcDialog extends StatefulWidget {
  const _ProcDialog({required this.herb});
  final HerbData herb;

  @override
  State<_ProcDialog> createState() => _ProcDialogState();
}

class _ProcDialogState extends State<_ProcDialog> {
  final _name = TextEditingController();
  final _note = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await appState.repo.addProc(widget.herb.id, _name.text, _note.text);
      appState.bumpData();
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = _cleanError(error);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return _dialogFrame(
      context,
      title: '添加炮制品',
      subtitle: '同一药材的不同炮制品可以有不同的走守、燥润与功效。炮制品只是一项分项维度，药材本身仍保留整体记录。',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _errorBox(_error),
          TextField(controller: _name, autofocus: true, decoration: const InputDecoration(labelText: '炮制品名称 *', hintText: '例如：生大黄、酒大黄、炮姜'), onSubmitted: (_) => _save()),
          _gap(12),
          TextField(controller: _note, maxLines: 3, decoration: const InputDecoration(labelText: '炮制说明 / 备注', hintText: '例如：泻下力强，走而不守；或炮制后降低毒性')),
        ],
      ),
      footer: _dialogActions(context, saving: _saving, onSave: _save),
    );
  }
}

// -----------------------------------------------------------------------------
// Tag evidence
// -----------------------------------------------------------------------------

class _TagDialog extends StatefulWidget {
  const _TagDialog({required this.herb, required this.tagDict, required this.refs});
  final HerbData herb;
  final List<DictEntry> tagDict;
  final List<RefEntry> refs;

  @override
  State<_TagDialog> createState() => _TagDialogState();
}

class _TagDialogState extends State<_TagDialog> {
  late String _cat;
  late String _code;
  int _procId = 0;
  int _refId = 0;
  String _conf = '';
  final _quote = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final cats = kTagCategoryOrder.where((c) => widget.tagDict.any((t) => t.cat == c)).toList();
    _cat = cats.isNotEmpty ? cats.first : 'qi';
    _code = _firstOrNull(widget.tagDict.where((t) => t.cat == _cat).map((t) => t.code)) ?? '';
  }

  @override
  void dispose() {
    _quote.dispose();
    super.dispose();
  }

  List<DictEntry> get _options => widget.tagDict.where((t) => t.cat == _cat).toList();

  Future<void> _save() async {
    if (_saving) return;
    if (_code.isEmpty) {
      setState(() => _error = '该类别下暂无可选药性，请先在文献与字典中添加');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await appState.repo.addTag(
        herbId: widget.herb.id,
        code: _code,
        procId: _procId == 0 ? null : _procId,
        refId: _refId == 0 ? null : _refId,
        quote: _quote.text,
        conf: _conf.isEmpty ? null : _conf,
      );
      appState.bumpData();
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = _cleanError(error);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_code.isEmpty && _options.isNotEmpty) _code = _options.first.code;
    final cats = kTagCategoryOrder.where((c) => widget.tagDict.any((t) => t.cat == c)).toList();
    return _dialogFrame(
      context,
      title: '添加药性证据',
      subtitle: '性味、走守、燥润等各自独立录入；可挂在药材整体（proc_id 为空）或某个炮制品上。每个可选标签都应尽量附出处与置信度。',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _errorBox(_error),
          _label('药性类别'),
          DropdownButtonFormField<String>(
            initialValue: _cat,
            isExpanded: true,
            dropdownColor: AppColors.paperLight,
            borderRadius: BorderRadius.circular(14),
            items: [for (final c in cats) DropdownMenuItem(value: c, child: Text(tagCategoryLabel(c)))],
            onChanged: (v) {
              if (v == null) return;
              setState(() {
                _cat = v;
                _code = _options.isNotEmpty ? _options.first.code : '';
              });
            },
          ),
          _gap(12),
          _label('取值'),
          DropdownButtonFormField<String>(
            key: ValueKey('tag_code_$_cat'),
            initialValue: _options.any((o) => o.code == _code) ? _code : (_options.isNotEmpty ? _options.first.code : null),
            isExpanded: true,
            dropdownColor: AppColors.paperLight,
            borderRadius: BorderRadius.circular(14),
            items: [for (final o in _options) DropdownMenuItem(value: o.code, child: Text(o.label))],
            onChanged: (v) => setState(() => _code = v ?? ''),
          ),
          _gap(12),
          _procDropdown(widget.herb.procs, _procId, (v) => setState(() => _procId = v)),
          _gap(12),
          _refDropdown(widget.refs, _refId, (v) => setState(() => _refId = v)),
          _gap(12),
          _confDropdown(_conf, (v) => setState(() => _conf = v)),
          _gap(12),
          TextField(controller: _quote, maxLines: 2, decoration: const InputDecoration(labelText: '原文摘录（可选）', hintText: '请尽量填写可直接核对的原句')),
        ],
      ),
      footer: _dialogActions(context, saving: _saving, onSave: _save, saveLabel: '添加记录'),
    );
  }
}

T? _firstOrNull<T>(Iterable<T> items) {
  final it = items.iterator;
  return it.moveNext() ? it.current : null;
}

// -----------------------------------------------------------------------------
// Locus evidence
// -----------------------------------------------------------------------------

class _LocusDialog extends StatefulWidget {
  const _LocusDialog({required this.herb, required this.refs});
  final HerbData herb;
  final List<RefEntry> refs;

  @override
  State<_LocusDialog> createState() => _LocusDialogState();
}

class _LocusDialogState extends State<_LocusDialog> {
  String _sys = 'jingluo';
  String _code = '肺';
  int _procId = 0;
  int _refId = 0;
  final _quote = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _quote.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await appState.repo.addLocus(
        herbId: widget.herb.id,
        sys: _sys,
        code: _code,
        procId: _procId == 0 ? null : _procId,
        refId: _refId == 0 ? null : _refId,
        quote: _quote.text,
      );
      appState.bumpData();
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = _cleanError(error);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final codes = kLocusCodes[_sys] ?? const <String>[];
    if (!codes.contains(_code) && codes.isNotEmpty) _code = codes.first;
    return _dialogFrame(
      context,
      title: '添加作用定位',
      subtitle: '归经（脏腑 / 经脉共用）、三焦、卫气营血、气血、表里是不同坐标系，分别存进 herb_locus。未收录不等于“否”。',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _errorBox(_error),
          _label('坐标体系'),
          DropdownButtonFormField<String>(
            initialValue: _sys,
            isExpanded: true,
            dropdownColor: AppColors.paperLight,
            borderRadius: BorderRadius.circular(14),
            items: [
              for (final sys in kLocusSystemOrder) DropdownMenuItem(value: sys, child: Text(kLocusSystemLabels[sys]!)),
            ],
            onChanged: (v) {
              if (v == null) return;
              setState(() {
                _sys = v;
                _code = (kLocusCodes[v] ?? const <String>[]).first;
              });
            },
          ),
          _gap(12),
          _label('定位取值', hint: _sys == 'jingluo' ? '存脏腑名；经脉全称由 meridian_map 映射显示' : null),
          DropdownButtonFormField<String>(
            key: ValueKey('locus_${_sys}_$_code'),
            initialValue: _code,
            isExpanded: true,
            dropdownColor: AppColors.paperLight,
            borderRadius: BorderRadius.circular(14),
            items: [
              for (final c in codes)
                DropdownMenuItem(
                  value: c,
                  child: Text(_sys == 'jingluo' ? '$c · ${kMeridianByOrgan[c] ?? c}' : c),
                ),
            ],
            onChanged: (v) => setState(() => _code = v ?? codes.first),
          ),
          _gap(12),
          _procDropdown(widget.herb.procs, _procId, (v) => setState(() => _procId = v)),
          _gap(12),
          _refDropdown(widget.refs, _refId, (v) => setState(() => _refId = v)),
          _gap(12),
          TextField(controller: _quote, maxLines: 2, decoration: const InputDecoration(labelText: '原文摘录（可选）', hintText: '例如：归肺、胃经')),
        ],
      ),
      footer: _dialogActions(context, saving: _saving, onSave: _save, saveLabel: '添加定位'),
    );
  }
}

// -----------------------------------------------------------------------------
// Effect evidence
// -----------------------------------------------------------------------------

class _EffectDialog extends StatefulWidget {
  const _EffectDialog({required this.herb, required this.effectDict, required this.refs});
  final HerbData herb;
  final List<DictEntry> effectDict;
  final List<RefEntry> refs;

  @override
  State<_EffectDialog> createState() => _EffectDialogState();
}

class _EffectDialogState extends State<_EffectDialog> {
  late String _cat;
  late String _code;
  int _lv = 0;
  int _procId = 0;
  int _refId = 0;
  String _conf = '';
  final _quote = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final cats = _orderedCats();
    _cat = cats.isNotEmpty ? cats.first : '';
    _code = _options.isNotEmpty ? _options.first.code : '';
  }

  @override
  void dispose() {
    _quote.dispose();
    super.dispose();
  }

  List<String> _orderedCats() {
    final cats = uniqueStrings(widget.effectDict.map((e) => e.cat));
    cats.sort((a, b) {
      final ia = _catOrder.indexOf(a);
      final ib = _catOrder.indexOf(b);
      if (ia == -1 && ib == -1) return a.compareTo(b);
      if (ia == -1) return 1;
      if (ib == -1) return -1;
      return ia.compareTo(ib);
    });
    return cats;
  }

  // Local copy avoids importing the UI palette into the data layer.
  static const _catOrder = [
    '清热', '解表', '补虚', '温里', '祛湿', '理气', '活血', '化痰止咳', '安神', '平肝息风',
    '开窍', '收涩', '泻下', '消食', '祛风湿', '止血', '其他',
  ];

  List<DictEntry> get _options => widget.effectDict.where((e) => e.cat == _cat).toList();

  Future<void> _save() async {
    if (_saving) return;
    if (_code.isEmpty) {
      setState(() => _error = '请先选择功效词条');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await appState.repo.addEffect(
        herbId: widget.herb.id,
        code: _code,
        lv: _lv,
        procId: _procId == 0 ? null : _procId,
        refId: _refId == 0 ? null : _refId,
        quote: _quote.text,
        conf: _conf.isEmpty ? null : _conf,
      );
      appState.bumpData();
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = _cleanError(error);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cats = _orderedCats();
    if (cats.isNotEmpty && !cats.contains(_cat)) _cat = cats.first;
    final options = _options;
    if (options.isNotEmpty && !options.any((o) => o.code == _code)) _code = options.first.code;
    return _dialogFrame(
      context,
      title: '添加功效证据',
      subtitle: '功效词条保存在 effect_dict（如“清热燥湿”“清热解毒”）。像“清肺热”这类功效 + 归经组合不预存，交给检索组合出来。',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _errorBox(_error),
          _label('功效大类'),
          DropdownButtonFormField<String>(
            initialValue: _cat.isEmpty ? null : _cat,
            isExpanded: true,
            dropdownColor: AppColors.paperLight,
            borderRadius: BorderRadius.circular(14),
            items: [for (final c in cats) DropdownMenuItem(value: c, child: Text(c))],
            onChanged: (v) {
              if (v == null) return;
              setState(() {
                _cat = v;
                _code = _options.isNotEmpty ? _options.first.code : '';
              });
            },
          ),
          _gap(12),
          _label('功效短语'),
          DropdownButtonFormField<String>(
            key: ValueKey('effect_${_cat}_$_code'),
            initialValue: options.any((o) => o.code == _code) ? _code : null,
            isExpanded: true,
            dropdownColor: AppColors.paperLight,
            borderRadius: BorderRadius.circular(14),
            items: [for (final o in options) DropdownMenuItem(value: o.code, child: Text(o.label))],
            onChanged: (v) => setState(() => _code = v ?? ''),
          ),
          _gap(12),
          _lvDropdown(_lv, (v) => setState(() => _lv = v), labelText: '权重 lv（3 主用 / 2 常用 / 1 兼用 / 0 未分级）'),
          _gap(12),
          _procDropdown(widget.herb.procs, _procId, (v) => setState(() => _procId = v)),
          _gap(12),
          _refDropdown(widget.refs, _refId, (v) => setState(() => _refId = v)),
          _gap(12),
          _confDropdown(_conf, (v) => setState(() => _conf = v)),
          _gap(12),
          TextField(controller: _quote, maxLines: 2, decoration: const InputDecoration(labelText: '原文摘录（可选）', hintText: '例如：清热燥湿，泻火解毒')),
        ],
      ),
      footer: _dialogActions(context, saving: _saving, onSave: _save, saveLabel: '添加功效'),
    );
  }
}

// -----------------------------------------------------------------------------
// Guiding relations
// -----------------------------------------------------------------------------

class _GuidingDialog extends StatefulWidget {
  const _GuidingDialog({required this.herb, required this.refs});
  final HerbData herb;
  final List<RefEntry> refs;

  @override
  State<_GuidingDialog> createState() => _GuidingDialogState();
}

class _GuidingDialogState extends State<_GuidingDialog> {
  String _role = 'yinjing';
  String _kind = '';
  String _target = '肺';
  String _dir = 'up';
  int _procId = 0;
  int _refId = 0;
  final _quote = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _quote.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await appState.repo.addGuiding(
        herbId: widget.herb.id,
        role: _role,
        kind: _kind.isEmpty ? null : _kind,
        target: _kind == 'jingluo' ? _target : null,
        dir: _kind == 'fangwei' ? _dir : null,
        procId: _procId == 0 ? null : _procId,
        refId: _refId == 0 ? null : _refId,
        quote: _quote.text,
      );
      appState.bumpData();
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = _cleanError(error);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return _dialogFrame(
      context,
      title: '添加引导关系',
      subtitle: '把引经报使、使药、药引作为独立关系记录并附出处，不由归经、走守自动推导。',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _errorBox(_error),
          _label('角色 role'),
          DropdownButtonFormField<String>(
            initialValue: _role,
            isExpanded: true,
            dropdownColor: AppColors.paperLight,
            borderRadius: BorderRadius.circular(14),
            items: [
              for (final e in kGuideRoleLabels.entries) DropdownMenuItem(value: e.key, child: Text(e.value)),
            ],
            onChanged: (v) => setState(() => _role = v ?? 'yinjing'),
          ),
          _gap(12),
          _label('指向类型 kind', hint: '归经靶向填 target；方位型只看 dir'),
          DropdownButtonFormField<String>(
            initialValue: _kind,
            isExpanded: true,
            dropdownColor: AppColors.paperLight,
            borderRadius: BorderRadius.circular(14),
            items: const [
              DropdownMenuItem(value: '', child: Text('未注明类型（只记录角色）')),
              DropdownMenuItem(value: 'jingluo', child: Text('归经靶向 · kind = jingluo')),
              DropdownMenuItem(value: 'fangwei', child: Text('方位趋向 · kind = fangwei')),
            ],
            onChanged: (v) => setState(() => _kind = v ?? ''),
          ),
          if (_kind == 'jingluo') ...[
            _gap(12),
            _label('目标脏腑 target', hint: 'target_sys 自动写入 jingluo'),
            DropdownButtonFormField<String>(
              initialValue: _target,
              isExpanded: true,
              dropdownColor: AppColors.paperLight,
              borderRadius: BorderRadius.circular(14),
              items: [
                for (final organ in kLocusCodes['jingluo']!)
                  DropdownMenuItem(value: organ, child: Text('$organ · ${kMeridianByOrgan[organ] ?? organ}')),
              ],
              onChanged: (v) => setState(() => _target = v ?? '肺'),
            ),
          ],
          if (_kind == 'fangwei') ...[
            _gap(12),
            _label('方向 dir'),
            DropdownButtonFormField<String>(
              initialValue: _dir,
              isExpanded: true,
              dropdownColor: AppColors.paperLight,
              borderRadius: BorderRadius.circular(14),
              items: [
                for (final e in kGuideDirLabels.entries) DropdownMenuItem(value: e.key, child: Text('${e.value} · ${e.key}')),
              ],
              onChanged: (v) => setState(() => _dir = v ?? 'up'),
            ),
          ],
          _gap(12),
          _procDropdown(widget.herb.procs, _procId, (v) => setState(() => _procId = v)),
          _gap(12),
          _refDropdown(widget.refs, _refId, (v) => setState(() => _refId = v)),
          _gap(12),
          TextField(controller: _quote, maxLines: 2, decoration: const InputDecoration(labelText: '原文依据（建议填写）', hintText: '例如：柴胡引少阳；桔梗载药上行')),
          const SizedBox(height: 10),
          const InfoNote(
            text: '引经药在定义上通常既归该经、又能引导他药。方向型（载药上行 / 引药下行）是另一类，可跨经，不要把 target 与归经绑成外键。',
            padding: EdgeInsets.all(11),
          ),
        ],
      ),
      footer: _dialogActions(context, saving: _saving, onSave: _save, saveLabel: '添加引导关系'),
    );
  }
}

// -----------------------------------------------------------------------------
// Bingji links
// -----------------------------------------------------------------------------

class _BingjiDialog extends StatefulWidget {
  const _BingjiDialog({required this.herb, required this.bingjiDict});
  final HerbData herb;
  final List<DictEntry> bingjiDict;

  @override
  State<_BingjiDialog> createState() => _BingjiDialogState();
}

class _BingjiDialogState extends State<_BingjiDialog> {
  late String _code;
  int _lv = 0;
  final _quote = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _code = widget.bingjiDict.isNotEmpty ? widget.bingjiDict.first.code : '';
  }

  @override
  void dispose() {
    _quote.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || _code.isEmpty) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await appState.repo.upsertHerbBingji(herbId: widget.herb.id, code: _code, lv: _lv, quote: _quote.text);
      appState.bumpData();
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = _cleanError(error);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return _dialogFrame(
      context,
      title: '关联病机',
      subtitle: '病机是病理状态（如肝郁气滞、湿阻中焦），既不是归经定位，也不是功效。权重表示该药针对此病机的常用程度。',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _errorBox(_error),
          _label('病机词条'),
          DropdownButtonFormField<String>(
            initialValue: _code.isEmpty ? null : _code,
            isExpanded: true,
            menuMaxHeight: 360,
            dropdownColor: AppColors.paperLight,
            borderRadius: BorderRadius.circular(14),
            items: [
              for (final b in widget.bingjiDict) DropdownMenuItem(value: b.code, child: Text('${b.cat} · ${b.label}')),
            ],
            onChanged: (v) => setState(() => _code = v ?? ''),
          ),
          _gap(12),
          _lvDropdown(_lv, (v) => setState(() => _lv = v), labelText: '病机关联权重 lv'),
          _gap(12),
          TextField(controller: _quote, maxLines: 2, decoration: const InputDecoration(labelText: '原文摘录 / 备注（可选）', hintText: '若同一病机已关联，保存时会更新权重与摘录')),
        ],
      ),
      footer: _dialogActions(context, saving: _saving, onSave: _save, saveLabel: '保存病机关联'),
    );
  }
}

// -----------------------------------------------------------------------------
// Herb-herb relationships
// -----------------------------------------------------------------------------

class _RelationDialog extends StatefulWidget {
  const _RelationDialog({required this.herb, required this.allHerbs, required this.refs});
  final HerbData herb;
  final List<HerbData> allHerbs;
  final List<RefEntry> refs;

  @override
  State<_RelationDialog> createState() => _RelationDialogState();
}

class _RelationDialogState extends State<_RelationDialog> {
  int _bId = 0;
  String _rel = 'xiangxu';
  int _refId = 0;
  final _quote = TextEditingController();
  bool _saving = false;
  String? _error;

  List<HerbData> get _others => widget.allHerbs.where((h) => h.id != widget.herb.id).toList();

  @override
  void initState() {
    super.initState();
    final others = _others;
    if (others.isNotEmpty) _bId = others.first.id;
  }

  @override
  void dispose() {
    _quote.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    if (_bId == 0) {
      setState(() => _error = '请先选择另一味药材（可先在药材库新增）');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await appState.repo.addRelation(aId: widget.herb.id, bId: _bId, rel: _rel, refId: _refId == 0 ? null : _refId, quote: _quote.text);
      appState.bumpData();
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = _cleanError(error);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final others = _others;
    if (others.isNotEmpty && !others.any((h) => h.id == _bId)) _bId = others.first.id;
    return _dialogFrame(
      context,
      title: '添加药材间关系',
      subtitle: '七情、十八反、十九畏属于药材之间的关系，另存 herb_rel，不当作任何一方的属性。relations 的方向为“当前药材 → 另一味药”。',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _errorBox(_error),
          _label('另一味药材'),
          DropdownButtonFormField<int>(
            initialValue: _bId == 0 ? null : _bId,
            isExpanded: true,
            menuMaxHeight: 360,
            dropdownColor: AppColors.paperLight,
            borderRadius: BorderRadius.circular(14),
            items: [
              for (final h in others) DropdownMenuItem(value: h.id, child: Text(h.nameCn)),
            ],
            onChanged: (v) => setState(() => _bId = v ?? 0),
          ),
          _gap(12),
          _label('关系类型 rel'),
          DropdownButtonFormField<String>(
            initialValue: _rel,
            isExpanded: true,
            dropdownColor: AppColors.paperLight,
            borderRadius: BorderRadius.circular(14),
            items: [
              for (final e in kRelLabels.entries) DropdownMenuItem(value: e.key, child: Text(e.value)),
            ],
            onChanged: (v) => setState(() => _rel = v ?? 'xiangxu'),
          ),
          _gap(12),
          _refDropdown(widget.refs, _refId, (v) => setState(() => _refId = v)),
          _gap(12),
          TextField(controller: _quote, maxLines: 2, decoration: const InputDecoration(labelText: '原文依据 / 备注（可选）', hintText: '例如：十八反：甘草反甘遂')),
          const SizedBox(height: 10),
          const InfoNote(
            text: '示例库只录入了少量常见配伍禁忌示例，并非完整清单。反佐配伍页会自动排除与主药存在“相反 / 十九畏”记载的候选；临床用药请核对权威资料。',
            color: AppColors.amberSoft,
            iconColor: AppColors.amber,
            padding: EdgeInsets.all(11),
          ),
        ],
      ),
      footer: _dialogActions(context, saving: _saving, onSave: _save, saveLabel: '添加关系'),
    );
  }
}
