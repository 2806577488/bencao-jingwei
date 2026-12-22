import 'package:material_ui/material_ui.dart';

import '../../app_state.dart';
import '../../data/catalog.dart';
import '../../data/herb_safety.dart';
import '../../data/models.dart';
import '../palette.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'herb_edit_dialogs.dart';

Color _locusAccent(String sys) {
  return switch (sys) {
    'jingluo' => AppColors.ink,
    'sanjiao' => AppColors.amber,
    'weiqiyingxue' => AppColors.plum,
    'qixue' => AppColors.cinnabar,
    'biaoli' => AppColors.jade,
    _ => AppColors.inkSoft,
  };
}

Color _locusSoft(String sys) {
  return switch (sys) {
    'jingluo' => AppColors.inkMist,
    'sanjiao' => AppColors.amberSoft,
    'weiqiyingxue' => AppColors.plumSoft,
    'qixue' => AppColors.cinnabarSoft,
    'biaoli' => AppColors.jadeSoft,
    _ => AppColors.paperDark,
  };
}

class HerbDetailPage extends StatefulWidget {
  const HerbDetailPage({super.key, required this.herbId});
  final int herbId;

  @override
  State<HerbDetailPage> createState() => _HerbDetailPageState();
}

class _HerbDetailPageState extends State<HerbDetailPage> {
  HerbData? _herb;
  List<RefEntry> _refs = [];
  List<HerbData> _family = [];
  bool _loading = true;
  String? _error;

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
      final herbFuture = appState.repo.getHerb(widget.herbId);
      final refsFuture = appState.repo.refs();
      final familyFuture = appState.repo.familyOf(widget.herbId);
      final herb = await herbFuture;
      final refs = await refsFuture;
      final family = await familyFuture;
      if (!mounted) return;
      setState(() {
        _herb = herb;
        _refs = refs;
        _family = family;
        _loading = false;
        _error = herb == null ? '没有找到这味药材，可能已被删除。' : null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.toString();
      });
    }
  }

  Future<void> _refresh() async {
    try {
      final herb = await appState.repo.getHerb(widget.herbId);
      final family = await appState.repo.familyOf(widget.herbId);
      if (!mounted) return;
      setState(() {
        _herb = herb;
        _family = family;
        _error = herb == null ? '没有找到这味药材，可能已被删除。' : null;
      });
    } catch (error) {
      if (mounted) showSnack(context, error.toString(), error: true);
    }
  }

  Future<void> _mutate(Future<void> Function() action, String successMessage) async {
    try {
      await action();
      appState.bumpData();
      await _refresh();
      if (mounted) showSnack(context, successMessage);
    } catch (error) {
      if (mounted) showSnack(context, error.toString(), error: true);
    }
  }

  Future<void> _editBasic() async {
    final herb = _herb;
    if (herb == null) return;
    final id = await showHerbBasicDialog(context, herb: herb);
    if (id != null) {
      await _refresh();
      if (mounted) showSnack(context, '基本信息已更新');
    }
  }

  Future<void> _addProc() async {
    final herb = _herb;
    if (herb == null) return;
    if (await showProcDialog(context, herb: herb)) {
      await _refresh();
      if (mounted) showSnack(context, '炮制品已添加');
    }
  }

  Future<void> _createVariant() async {
    final herb = _herb;
    if (herb == null) return;
    final id = await showHerbBasicDialog(context, presetParent: herb);
    if (id != null && mounted) {
      await _refresh();
      if (mounted) showSnack(context, '已新增同组独立条目：可继续为它补充性味、功效与证据。');
    }
  }

  void _openFamilyMember(HerbData member) {
    if (member.id == widget.herbId) return;
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => HerbDetailPage(herbId: member.id)));
  }

  Future<void> _deleteProc(ProcInfo p) async {
    final herb = _herb;
    if (herb == null) return;
    final ok = await showConfirmDialog(
      context,
      title: '删除炮制品「${p.name}」？',
      message: '挂在它下面的分项药性、定位、功效与引导记录会一并移除。药材整体的记录不受影响。',
      confirmLabel: '删除',
      danger: true,
    );
    if (!ok) return;
    await _mutate(() => appState.repo.deleteProc(p.id), '已删除炮制品');
  }

  Future<void> _addTag() async {
    final herb = _herb;
    if (herb == null) return;
    try {
      final tagDict = await appState.repo.tagDict();
      if (!mounted) return;
      if (await showTagDialog(context, herb: herb, tagDict: tagDict, refs: _refs)) {
        await _refresh();
        if (mounted) showSnack(context, '药性证据已添加');
      }
    } catch (error) {
      if (mounted) showSnack(context, error.toString(), error: true);
    }
  }

  Future<void> _addLocus() async {
    final herb = _herb;
    if (herb == null) return;
    if (await showLocusDialog(context, herb: herb, refs: _refs)) {
      await _refresh();
      if (mounted) showSnack(context, '作用定位已添加');
    }
  }

  Future<void> _addEffect() async {
    final herb = _herb;
    if (herb == null) return;
    try {
      final effectDict = await appState.repo.effectDict();
      if (!mounted) return;
      if (await showEffectDialog(context, herb: herb, effectDict: effectDict, refs: _refs)) {
        await _refresh();
        if (mounted) showSnack(context, '功效证据已添加');
      }
    } catch (error) {
      if (mounted) showSnack(context, error.toString(), error: true);
    }
  }

  Future<void> _addGuiding() async {
    final herb = _herb;
    if (herb == null) return;
    if (await showGuidingDialog(context, herb: herb, refs: _refs)) {
      await _refresh();
      if (mounted) showSnack(context, '引导关系已添加');
    }
  }

  Future<void> _addBingji() async {
    final herb = _herb;
    if (herb == null) return;
    try {
      final bingjiDict = await appState.repo.bingjiDict();
      if (!mounted) return;
      if (await showBingjiDialog(context, herb: herb, bingjiDict: bingjiDict)) {
        await _refresh();
        if (mounted) showSnack(context, '病机关联已保存');
      }
    } catch (error) {
      if (mounted) showSnack(context, error.toString(), error: true);
    }
  }

  Future<void> _addRelation() async {
    final herb = _herb;
    if (herb == null) return;
    try {
      final all = await appState.repo.allHerbs();
      if (!mounted) return;
      if (await showRelationDialog(context, herb: herb, allHerbs: all, refs: _refs)) {
        await _refresh();
        if (mounted) showSnack(context, '药材关系已添加');
      }
    } catch (error) {
      if (mounted) showSnack(context, error.toString(), error: true);
    }
  }

  Future<void> _deleteHerb() async {
    final herb = _herb;
    if (herb == null) return;
    final ok = await showConfirmDialog(
      context,
      title: '删除药材「${herb.nameCn}」？',
      message: '会同时删除这味药材的炮制品、药性证据、定位、功效、引导关系与病机关联。相关药对关系也会一并移除，字典与文献本身保留。此操作不可撤销。',
      confirmLabel: '确认删除',
      danger: true,
    );
    if (!ok || !mounted) return;
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await appState.repo.deleteHerb(herb.id);
      appState.bumpData();
      navigator.pop();
      messenger.showSnackBar(SnackBar(content: Text('已删除药材「${herb.nameCn}」')));
    } catch (error) {
      if (mounted) showSnack(context, error.toString(), error: true);
    }
  }

  void _openCompatibility() {
    final herb = _herb;
    if (herb == null) return;
    final navigator = Navigator.of(context);
    appState.openCompatibility(herb.id);
    navigator.popUntil((route) => route.isFirst);
  }

  Future<void> _showManager({required bool tags}) async {
    final herb = _herb;
    if (herb == null) return;
    final entries = tags
        ? [
            for (final t in herb.ownTags)
              _ManageEntry(
                id: t.id,
                title: '${tagCategoryLabel(t.cat)} · ${t.label}${t.procName == null ? '' : '（${t.procName}）'}',
                subtitle: [
                  if (t.refTitle != null) t.refTitle!,
                  if (t.conf != null) '置信度 ${kConfLabels[t.conf] ?? t.conf}',
                  if (t.quote != null && t.quote!.isNotEmpty) '“${t.quote}”',
                ].join(' · '),
              ),
          ]
        : [
            for (final l in herb.ownLoci)
              _ManageEntry(
                id: l.id,
                title: '${kLocusSystemLabels[l.sys] ?? l.sys} · ${locusCodeLabel(l.sys, l.code, full: true)}${l.procName == null ? '' : '（${l.procName}）'}',
                subtitle: [
                  if (l.refTitle != null) l.refTitle!,
                  if (l.quote != null && l.quote!.isNotEmpty) '“${l.quote}”',
                ].join(' · '),
              ),
          ];
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      constraints: const BoxConstraints(maxWidth: 680),
      builder: (sheetContext) => _EvidenceManagerSheet(
        title: tags ? '药性证据管理' : '作用定位管理',
        emptyText: tags ? '还没有药性证据' : '还没有作用定位',
        entries: entries,
        onDelete: (id) async {
          if (tags) {
            await appState.repo.deleteTag(id);
          } else {
            await appState.repo.deleteLocus(id);
          }
          appState.bumpData();
          await _refresh();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return Scaffold(
      backgroundColor: AppColors.paper,
      appBar: AppBar(
        backgroundColor: const Color(0xFFF8F4EA),
        title: Text(_herb?.nameCn ?? '药材详情', style: serifStyle(size: 20, height: 1.3)),
        actions: [
          if (_herb != null) ...[
            if (width >= 760)
              TextButton.icon(
                onPressed: _editBasic,
                icon: const Icon(Icons.edit_outlined, size: 17),
                label: const Text('编辑基本信息'),
              )
            else
              IconButton(tooltip: '编辑基本信息', onPressed: _editBasic, icon: const Icon(Icons.edit_outlined)),
            PopupMenuButton<String>(
              tooltip: '更多操作',
              onSelected: (value) {
                if (value == 'basic') _editBasic();
                if (value == 'compat') _openCompatibility();
                if (value == 'delete') _deleteHerb();
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'basic', child: Row(children: [Icon(Icons.edit_outlined, size: 17), SizedBox(width: 9), Text('编辑基本信息')])),
                PopupMenuItem(value: 'compat', child: Row(children: [Icon(Icons.balance_outlined, size: 17), SizedBox(width: 9), Text('在反佐配伍中分析')])),
                PopupMenuDivider(),
                PopupMenuItem(
                  value: 'delete',
                  child: Row(children: [Icon(Icons.delete_outline_rounded, size: 17, color: AppColors.danger), SizedBox(width: 9), Text('删除药材', style: TextStyle(color: AppColors.danger))]),
                ),
              ],
            ),
            const SizedBox(width: 8),
          ],
        ],
      ),
      body: _loading
          ? const LoadingPane(message: '正在展开药材档案…')
          : _error != null || _herb == null
              ? ErrorPane(message: _error ?? '药材不存在', onRetry: _load)
              : _buildBody(context, _herb!),
    );
  }

  Widget _buildBody(BuildContext context, HerbData herb) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFF9F5EB), AppColors.paper]),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          final wide = w >= 980;
          final pad = w >= 760 ? 28.0 : 16.0;
          final effects = _effectsCard(herb);
          final usage = _usageCard(herb);
          final tags = _tagsCard(herb);
          final loci = _lociCard(herb);
          final guides = _guidesCard(herb);
          final bingji = _bingjiCard(herb);
          final relations = _relationsCard(herb);
          final variants = _variantsCard(herb);
          final procs = herb.procs.isEmpty ? null : _procsCard(herb);
          final refs = _refsCard(herb);
          final sections = wide
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: Column(children: [
                      effects,
                      if (usage != null) ...[const SizedBox(height: 16), usage],
                      const SizedBox(height: 16),
                      tags,
                      const SizedBox(height: 16),
                      loci,
                      const SizedBox(height: 16),
                      bingji,
                    ])),
                    const SizedBox(width: 18),
                    Expanded(child: Column(children: [
                      guides,
                      const SizedBox(height: 16),
                      relations,
                      const SizedBox(height: 16),
                      variants,
                      if (procs != null) ...[const SizedBox(height: 16), procs],
                      const SizedBox(height: 16),
                      refs,
                    ])),
                  ],
                )
              : Column(children: [
                  effects,
                  if (usage != null) ...[const SizedBox(height: 14), usage],
                  const SizedBox(height: 14),
                  tags,
                  const SizedBox(height: 14),
                  guides,
                  const SizedBox(height: 14),
                  loci,
                  const SizedBox(height: 14),
                  bingji,
                  const SizedBox(height: 14),
                  relations,
                  const SizedBox(height: 14),
                  variants,
                  if (procs != null) ...[const SizedBox(height: 14), procs],
                  const SizedBox(height: 14),
                  refs,
                ]);
          return SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(pad, 22, pad, 48),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1180),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildHero(context, herb, w),
                    if (safetyNoteForHerb(herb.nameCn, herb.parentName) != null) ...[
                      const SizedBox(height: 14),
                      InfoNote(
                        text: safetyNoteForHerb(herb.nameCn, herb.parentName)!,
                        color: AppColors.dangerSoft,
                        iconColor: AppColors.danger,
                        icon: Icons.gpp_maybe_outlined,
                      ),
                    ],
                    const SizedBox(height: 18),
                    sections,
                    const SizedBox(height: 22),
                    Center(
                      child: Text('本草经纬 · 药材档案与证据用于学习检索，不构成诊疗建议',
                          style: sansStyle(size: 11.5, color: AppColors.textFaint)),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildHero(BuildContext context, HerbData herb, double width) {
    final compact = width < 760;
    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(herb.nameCn, style: serifStyle(size: compact ? 31 : 36, height: 1.28)),
            if (herb.latin != null)
              Text(herb.latin!,
                  style: sansStyle(size: 12.5, color: AppColors.textMuted, height: 1.5).copyWith(fontStyle: FontStyle.italic)),
          ],
        ),
        const SizedBox(height: 7),
        Wrap(
          spacing: 10,
          runSpacing: 5,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (herb.family != null && herb.family!.isNotEmpty) Text('科属  ${herb.family}', style: sansStyle(size: 12.5, color: AppColors.textSoft)),
            if (herb.family != null && herb.family!.isNotEmpty && herb.part != null) Container(width: 3, height: 3, decoration: const BoxDecoration(color: AppColors.textFaint, shape: BoxShape.circle)),
            if (herb.part != null && herb.part!.isNotEmpty) Text('药用部位  ${herb.part}', style: sansStyle(size: 12.5, color: AppColors.textSoft)),
          ],
        ),
        if (herb.aliases.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text('又名  ${herb.aliases.join('、')}', style: sansStyle(size: 12.3, color: AppColors.textMuted, height: 1.6)),
        ],
        const SizedBox(height: 12),
        Wrap(
          spacing: 7,
          runSpacing: 7,
          children: [
            TagBadge(
              label: '引药标记 · ${isGuideLabel(herb.isGuide)}',
              background: herb.isGuide == 1 ? AppColors.cinnabarSoft : AppColors.paperDark,
              foreground: herb.isGuide == 1 ? AppColors.cinnabarDark : AppColors.textMuted,
              icon: Icons.bookmark_border_rounded,
              fontSize: 11.5,
            ),
            for (final role in herb.guideRoleLabels)
              TagBadge(label: role, background: AppColors.goldSoft, foreground: AppColors.amber, icon: Icons.alt_route_rounded, fontSize: 11.5),
            if (herb.procs.isNotEmpty)
              TagBadge(label: '${herb.procs.length} 种炮制分项', background: AppColors.jadeSoft, foreground: AppColors.jade, icon: Icons.layers_outlined, fontSize: 11.5),
            if (herb.isVariant) VariantBadge(herb: herb, fontSize: 11.5),
            if (_family.length > 1)
              TagBadge(
                label: '同组 ${_family.length - 1} 个分列条目',
                background: AppColors.blueSoft,
                foreground: AppColors.blue,
                icon: Icons.compare_arrows_rounded,
                fontSize: 11.5,
              ),
          ],
        ),
      ],
    );
    final actions = Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        OutlinedButton.icon(
          onPressed: _openCompatibility,
          icon: const Icon(Icons.balance_outlined, size: 17),
          label: const Text('在反佐配伍中分析'),
        ),
      ],
    );
    return PaperCard(
      padding: EdgeInsets.all(compact ? 18 : 24),
      shadow: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (compact) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SealMark(size: 58, char: herb.nameCn.characters.first, color: AppColors.ink),
                const SizedBox(width: 14),
                Expanded(child: info),
              ],
            ),
            const SizedBox(height: 14),
            actions,
          ] else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SealMark(size: 68, char: herb.nameCn.characters.first, color: AppColors.ink),
                const SizedBox(width: 18),
                Expanded(child: info),
                const SizedBox(width: 14),
                actions,
              ],
            ),
          const SizedBox(height: 18),
          const SoftDivider(),
          const SizedBox(height: 14),
          _buildQuickFacts(herb),
        ],
      ),
    );
  }

  Widget _buildQuickFacts(HerbData herb) {
    final qi = herb.qiLabels.isEmpty ? '未收录' : herb.qiLabels.join('、');
    final wei = herb.weiLabels.isEmpty ? '未收录' : herb.weiLabels.join('、');
    final du = herb.duLabels.isEmpty ? '未收录' : herb.duLabels.join('、');
    final organs = herb.organs.isEmpty ? '未收录' : herb.organs.map((o) => '$o（${kMeridianByOrgan[o] ?? o}）').join('  ');
    final sanjiao = herb.sanjiao.isEmpty ? '未收录' : herb.sanjiao.join(' · ');
    return Wrap(
      spacing: 28,
      runSpacing: 13,
      children: [
        _QuickFact(label: '四气', value: qi, valueColor: const {'温', '热'}.contains(qi) ? AppColors.cinnabarDark : AppColors.ink),
        _QuickFact(label: '五味', value: wei, valueColor: AppColors.amber),
        _QuickFact(
          label: '毒性',
          value: herb.duUnlisted ? '药典未列毒性' : du,
          valueColor: herb.duUnlisted
              ? AppColors.amber
              : (du == '无毒' ? AppColors.jade : (du == '未收录' ? AppColors.textMuted : AppColors.danger)),
        ),
        _QuickFact(label: '三焦', value: sanjiao, valueColor: AppColors.text),
        _QuickFact(label: '归经', value: organs, valueColor: AppColors.ink, wide: true),
      ],
    );
  }

  Widget _sectionCard({required String title, String? subtitle, Widget? trailing, required Widget child}) {
    return PaperCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(title: title, subtitle: subtitle, trailing: trailing),
          const SizedBox(height: 15),
          child,
        ],
      ),
    );
  }

  Widget _actions(List<Widget> children) => Row(mainAxisSize: MainAxisSize.min, children: children);

  Widget _actionButton(IconData icon, String label, VoidCallback onTap) {
    return TextButton.icon(
      onPressed: onTap,
      style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4), minimumSize: const Size(0, 30), tapTargetSize: MaterialTapTargetSize.shrinkWrap),
      icon: Icon(icon, size: 15),
      label: Text(label, style: const TextStyle(fontSize: 12.3)),
    );
  }

  Widget _emptyBlock(String text, {IconData icon = Icons.info_outline_rounded, Color? color}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
      decoration: BoxDecoration(color: color ?? AppColors.paper, borderRadius: BorderRadius.circular(12)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(padding: const EdgeInsets.only(top: 1), child: Icon(icon, size: 16, color: AppColors.textMuted)),
          const SizedBox(width: 9),
          Expanded(child: Text(text, style: sansStyle(size: 12.5, color: AppColors.textMuted, height: 1.65))),
        ],
      ),
    );
  }

  Widget _deleteButton({required String tooltip, required VoidCallback onTap}) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onTap,
      visualDensity: VisualDensity.compact,
      padding: const EdgeInsets.all(5),
      constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
      icon: const Icon(Icons.close_rounded, size: 16, color: AppColors.textFaint),
    );
  }

  Widget _evidenceLine(String? refTitle, String? quote) {
    final parts = <String>[
      if (refTitle != null && refTitle.isNotEmpty) refTitle,
      if (quote != null && quote.isNotEmpty) '“$quote”',
    ];
    if (parts.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text(parts.join('  ·  '), style: sansStyle(size: 11.5, color: AppColors.textFaint, height: 1.6)),
    );
  }

  Widget _rawBlock(String label, String? value, Color accent) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 11),
      decoration: BoxDecoration(color: AppColors.paper, borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: sansStyle(size: 11.2, weight: FontWeight.w700, color: accent, height: 1.5)),
          const SizedBox(height: 3),
          Text(value == null || value.isEmpty ? '未录入' : value,
              style: sansStyle(size: 13, color: value == null || value.isEmpty ? AppColors.textFaint : AppColors.textSoft, height: 1.75)),
        ],
      ),
    );
  }

  Widget? _usageCard(HerbData herb) {
    final usage = herb.usageText?.trim();
    final caution = herb.cautionText?.trim();
    final hasUsage = usage != null && usage.isNotEmpty;
    final hasCaution = caution != null && caution.isNotEmpty;
    if (!hasUsage && !hasCaution) return null;
    return _sectionCard(
      title: '用法用量与注意',
      subtitle: '《中国药典》2020 年版一部摘录（第 6 条来源）；仅供资料查阅，不是个人处方。剂量、煎服法与疗程须由医师辨证决定，切勿自行照用。',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _rawBlock('用法与用量', hasUsage ? usage : null, AppColors.blue),
          if (hasCaution) ...[
            const SizedBox(height: 8),
            _rawBlock('使用注意', caution, AppColors.cinnabar),
          ],
        ],
      ),
    );
  }

  Widget _effectsCard(HerbData herb) {
    final sorted = [...herb.ownEffects]..sort((a, b) {
        final lv = b.lv.compareTo(a.lv);
        return lv != 0 ? lv : a.id.compareTo(b.id);
      });
    return _sectionCard(
      title: '功效与主治',
      subtitle: '功效用词条（effect_dict）保留，权重 3 主用 / 2 常用 / 1 兼用 / 0 未分级；整句原文另存作兜底。',
      trailing: _actionButton(Icons.add_rounded, '添加功效', _addEffect),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (sorted.isEmpty)
            _emptyBlock('尚未录入功效词条。点击“添加功效”，可从功效码表选择短语并设置权重。')
          else
            for (final e in sorted) ...[
              Container(
                padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
                decoration: BoxDecoration(color: AppColors.paper, borderRadius: BorderRadius.circular(12)),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      margin: const EdgeInsets.only(top: 5),
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(color: effectAccent(e.cat), shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 7,
                            runSpacing: 5,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(e.label, style: sansStyle(size: 14.5, weight: FontWeight.w600, color: AppColors.text, height: 1.45)),
                              TagBadge(label: e.cat, background: effectAccent(e.cat).withValues(alpha: 0.11), foreground: effectAccent(e.cat), fontSize: 10.8, padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2)),
                              if (e.procName != null)
                                TagBadge(label: e.procName!, background: AppColors.paperDark, foreground: AppColors.textSoft, fontSize: 10.8, padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2)),
                              LevelDots(lv: e.lv, size: 6.5, gap: 2.5),
                              if (e.conf != null)
                                Text('置信度 ${kConfLabels[e.conf] ?? e.conf}', style: sansStyle(size: 10.8, color: AppColors.textFaint)),
                            ],
                          ),
                          _evidenceLine(e.refTitle, e.quote),
                        ],
                      ),
                    ),
                    _deleteButton(
                      tooltip: '删除这条功效证据',
                      onTap: () => _mutate(() => appState.repo.deleteEffect(e.id), '已删除功效证据'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 7),
            ],
          const SizedBox(height: 6),
          _rawBlock('功效原文 / 整理文本', herb.effectRaw, AppColors.amber),
          const SizedBox(height: 8),
          _rawBlock('主治原文 / 整理文本', herb.indicationRaw, AppColors.blue),
        ],
      ),
    );
  }

  Widget _tagsCard(HerbData herb) {
    final groups = <String, List<TagLink>>{};
    for (final t in herb.ownTags) {
      groups.putIfAbsent(t.cat, () => []).add(t);
    }
    final orderedCats = kTagCategoryOrder.where(groups.containsKey).toList()
      ..addAll(groups.keys.where((c) => !kTagCategoryOrder.contains(c)));
    return _sectionCard(
      title: '药性全谱',
      subtitle: '四气、五味、毒性是基础；走守、燥润、刚柔等是可选扩展，须区分药材整体与炮制品，并保留出处。',
      trailing: _actions([
        _actionButton(Icons.add_rounded, '添加', _addTag),
        _actionButton(Icons.tune_rounded, '管理', () => _showManager(tags: true)),
      ]),
      child: groups.isEmpty
          ? _emptyBlock('尚未录入任何药性标签。')
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final cat in orderedCats) ...[
                  Padding(
                    padding: const EdgeInsets.only(bottom: 9),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 58,
                          child: Padding(
                            padding: const EdgeInsets.only(top: 5),
                            child: Text(tagCategoryLabel(cat), style: sansStyle(size: 12.5, weight: FontWeight.w600, color: AppColors.textMuted)),
                          ),
                        ),
                        Expanded(
                          child: Wrap(
                            spacing: 7,
                            runSpacing: 7,
                            children: [
                              for (final t in _distinctTags(groups[cat]!))
                                TagBadge(
                                  label: t.procName == null ? t.label : '${t.label} · ${t.procName}',
                                  background: tagAccent(cat).withValues(alpha: 0.10),
                                  foreground: tagAccent(cat),
                                  fontSize: 12.5,
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                Text('共 ${herb.ownTags.length} 条药性证据 · 点击“管理”可看出处、置信度或删除单条记录。',
                    style: sansStyle(size: 11, color: AppColors.textFaint, height: 1.5)),
              ],
            ),
    );
  }

  List<TagLink> _distinctTags(List<TagLink> links) {
    final seen = <String>{};
    final out = <TagLink>[];
    for (final t in links) {
      final key = '${t.cat}|${t.label}|${t.procName ?? ''}';
      if (seen.add(key)) out.add(t);
    }
    return out;
  }

  Widget _lociCard(HerbData herb) {
    final groups = <String, List<LocusLink>>{};
    for (final l in herb.ownLoci) {
      groups.putIfAbsent(l.sys, () => []).add(l);
    }
    final ordered = kLocusSystemOrder.where(groups.containsKey).toList()
      ..addAll(groups.keys.where((s) => !kLocusSystemOrder.contains(s)));
    return _sectionCard(
      title: '作用定位',
      subtitle: '归经与经脉共用一套 jingluo 坐标；三焦、卫气营血、气血、表里各自独立。未收录不等于“否”。',
      trailing: _actions([
        _actionButton(Icons.add_rounded, '添加', _addLocus),
        _actionButton(Icons.tune_rounded, '管理', () => _showManager(tags: false)),
      ]),
      child: groups.isEmpty
          ? _emptyBlock('尚未录入归经、三焦或其他作用定位。')
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final sys in ordered) ...[
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 74,
                          child: Padding(
                            padding: const EdgeInsets.only(top: 5),
                            child: Text(kLocusSystemLabels[sys] ?? sys, style: sansStyle(size: 12.5, weight: FontWeight.w600, color: AppColors.textMuted)),
                          ),
                        ),
                        Expanded(
                          child: Wrap(
                            spacing: 7,
                            runSpacing: 7,
                            children: [
                              for (final l in _distinctLoci(groups[sys]!))
                                TagBadge(
                                  label: sys == 'jingluo'
                                      ? '${l.code} · ${kMeridianByOrgan[l.code] ?? l.code}${l.procName == null ? '' : ' · ${l.procName}'}'
                                      : '${l.code}${l.procName == null ? '' : ' · ${l.procName}'}',
                                  background: _locusSoft(sys),
                                  foreground: _locusAccent(sys),
                                  fontSize: 12.5,
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                Text('共 ${herb.ownLoci.length} 条定位证据 · 示例库未预置三焦归属；归经不可反推三焦，三焦须独立辨证录入。',
                    style: sansStyle(size: 11, color: AppColors.textFaint, height: 1.5)),
              ],
            ),
    );
  }

  List<LocusLink> _distinctLoci(List<LocusLink> links) {
    final seen = <String>{};
    final out = <LocusLink>[];
    for (final l in links) {
      final key = '${l.sys}|${l.code}|${l.procName ?? ''}';
      if (seen.add(key)) out.add(l);
    }
    return out;
  }

  Widget _guidesCard(HerbData herb) {
    return _sectionCard(
      title: '引导关系',
      subtitle: '引经报使、使药、药引分别记录，不由归经或走守自动推导。未收录只是“尚无证据”，不等于“不能引经”。',
      trailing: _actionButton(Icons.add_rounded, '添加引导', _addGuiding),
      child: herb.ownGuides.isEmpty
          ? _emptyBlock('未收录引导证据。走而不守不等于能做引药，归经也不等于引经；请不要据此推断。', icon: Icons.alt_route_rounded, color: AppColors.amberSoft)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final g in herb.ownGuides) ...[
                  Container(
                    padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
                    decoration: BoxDecoration(color: AppColors.paper, borderRadius: BorderRadius.circular(12)),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          margin: const EdgeInsets.only(top: 2),
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(color: AppColors.cinnabarSoft, borderRadius: BorderRadius.circular(8)),
                          child: const Icon(Icons.alt_route_rounded, size: 15, color: AppColors.cinnabar),
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: 7,
                                runSpacing: 5,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  TagBadge(label: g.roleLabel, background: AppColors.cinnabar, foreground: AppColors.paperLight, fontSize: 11, padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3)),
                                  Text(g.destination, style: sansStyle(size: 14, weight: FontWeight.w600, color: AppColors.text, height: 1.45)),
                                  TagBadge(label: g.kindLabel, background: AppColors.paperDark, foreground: AppColors.textSoft, fontSize: 10.8, padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2)),
                                  if (g.procName != null)
                                    TagBadge(label: g.procName!, background: AppColors.paperDark, foreground: AppColors.textSoft, fontSize: 10.8, padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2)),
                                ],
                              ),
                              _evidenceLine(g.refTitle, g.quote),
                            ],
                          ),
                        ),
                        _deleteButton(tooltip: '删除这条引导记录', onTap: () => _mutate(() => appState.repo.deleteGuiding(g.id), '已删除引导记录')),
                      ],
                    ),
                  ),
                  const SizedBox(height: 7),
                ],
                Text('共 ${herb.ownGuides.length} 条引导证据 · 每一条都应能回到原文或明确的整理依据。',
                    style: sansStyle(size: 11, color: AppColors.textFaint, height: 1.5)),
              ],
            ),
    );
  }

  Widget _bingjiCard(HerbData herb) {
    final list = herb.distinctBingji;
    return _sectionCard(
      title: '病机关联',
      subtitle: '病机是从证候入手的入口；它既不是定位，也不是功效。多选病机时取任一命中，权重用于排序。',
      trailing: _actionButton(Icons.add_rounded, '关联病机', _addBingji),
      child: list.isEmpty
          ? _emptyBlock('尚未关联病机词条。')
          : Column(
              children: [
                for (final b in list) ...[
                  Container(
                    padding: const EdgeInsets.fromLTRB(11, 9, 6, 9),
                    decoration: BoxDecoration(color: AppColors.paper, borderRadius: BorderRadius.circular(11)),
                    child: Row(
                      children: [
                        TagBadge(label: b.cat, background: AppColors.blueSoft, foreground: AppColors.blue, fontSize: 11, padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3)),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(b.label, style: sansStyle(size: 13.5, weight: FontWeight.w500, color: AppColors.text, height: 1.45)),
                              if (b.quote != null && b.quote!.isNotEmpty) _evidenceLine(null, b.quote),
                            ],
                          ),
                        ),
                        const SizedBox(width: 5),
                        LevelDots(lv: b.lv, showLabel: false, size: 6.5, gap: 2.5),
                        const SizedBox(width: 6),
                        _deleteButton(tooltip: '移除该病机关联', onTap: () => _mutate(() => appState.repo.deleteHerbBingji(herb.id, b.code), '已移除病机关联')),
                      ],
                    ),
                  ),
                  const SizedBox(height: 7),
                ],
              ],
            ),
    );
  }

  Widget _relationsCard(HerbData herb) {
    return _sectionCard(
      title: '配伍关系',
      subtitle: '七情、十八反、十九畏是药材之间的关系（herb_rel），不是任何一方的固有属性。',
      trailing: _actionButton(Icons.add_rounded, '添加关系', _addRelation),
      child: herb.relations.isEmpty
          ? _emptyBlock('示例库没有直接与「${herb.nameCn}」相关的药对记载。空白不代表没有配伍关系，只代表本库尚未收录。')
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final r in herb.relations) ...[
                  Container(
                    padding: const EdgeInsets.fromLTRB(11, 9, 6, 9),
                    decoration: BoxDecoration(color: r.isContraindicated ? AppColors.dangerSoft.withValues(alpha: 0.55) : AppColors.paper, borderRadius: BorderRadius.circular(11)),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 1),
                          child: TagBadge(
                            label: kRelShortLabels[r.rel] ?? r.rel,
                            background: r.isContraindicated ? AppColors.dangerSoft : AppColors.jadeSoft,
                            foreground: r.isContraindicated ? AppColors.danger : AppColors.jade,
                            fontSize: 11.3,
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          ),
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${r.aName}  →  ${r.bName}', style: sansStyle(size: 13.5, weight: FontWeight.w600, color: AppColors.text, height: 1.5)),
                              _evidenceLine(r.refTitle, r.quote),
                            ],
                          ),
                        ),
                        _deleteButton(tooltip: '删除这条药对关系', onTap: () => _mutate(() => appState.repo.deleteRelation(r.id), '已删除药对关系')),
                      ],
                    ),
                  ),
                  const SizedBox(height: 7),
                ],
                Text('示例库仅录入少量配伍关系，并非完整禁忌清单。', style: sansStyle(size: 11, color: AppColors.textFaint, height: 1.5)),
              ],
            ),
    );
  }

  Widget _variantsCard(HerbData herb) {
    final others = _family.where((m) => m.id != herb.id).toList();
    return _sectionCard(
      title: '同组药材 · 炮制品与地域品种',
      subtitle: '炮制规格、地域来源或基原品种不同，性味功效侧重可以不同。以下条目各自是独立药材，可分别打开档案、对比药性、分别选入配药台。',
      trailing: _actionButton(Icons.add_rounded, '新增分列条目', _createVariant),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (herb.isVariant)
            Container(
              margin: const EdgeInsets.only(bottom: 9),
              padding: const EdgeInsets.fromLTRB(11, 9, 11, 9),
              decoration: BoxDecoration(
                color: AppColors.amberSoft.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 1),
                    child: Icon(Icons.info_outline_rounded, size: 16, color: AppColors.amber),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      [
                        '本条：${herb.variantKindLabel}${herb.parentName == null ? '' : ' · 同组 ${herb.parentName}'}',
                        if (herb.variantNote != null && herb.variantNote!.isNotEmpty) herb.variantNote!,
                      ].join('\n'),
                      style: sansStyle(size: 12.2, color: AppColors.textSoft, height: 1.65),
                    ),
                  ),
                ],
              ),
            ),
          if (others.isEmpty)
            _emptyBlock('这一条暂未关联其他炮制品或地域/品种分列条目。可以点右上角“新增分列条目”，把它建成一味独立药材并归属到同组。')
          else
            for (final m in others) ...[
              _familyMemberTile(m),
              const SizedBox(height: 8),
            ],
        ],
      ),
    );
  }

  Widget _familyMemberTile(HerbData m) {
    final nature = [...m.qiLabels, ...m.weiLabels].join('、');
    final effects = m.distinctEffects.take(4).map((e) => e.label).join('、');
    return InkWell(
      onTap: () => _openFamilyMember(m),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
        decoration: BoxDecoration(color: AppColors.paper, borderRadius: BorderRadius.circular(12)),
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
                      Text(m.nameCn, style: serifStyle(size: 17, height: 1.3)),
                      if (m.isVariant)
                        VariantBadge(herb: m, fontSize: 10)
                      else
                        const TagBadge(
                          label: '本品',
                          background: AppColors.inkMist,
                          foreground: AppColors.ink,
                          fontSize: 10,
                          padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    [
                      if (nature.isNotEmpty) nature,
                      if (m.organs.isNotEmpty) '归 ${m.organs.take(4).join('、')}',
                      if (effects.isNotEmpty) effects,
                    ].join(' · '),
                    style: sansStyle(size: 11.8, color: AppColors.textSoft, height: 1.55),
                  ),
                  if (m.variantNote != null && m.variantNote!.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      m.variantNote!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: sansStyle(size: 11.3, color: AppColors.textMuted, height: 1.55),
                    ),
                  ],
                ],
              ),
            ),
            const Padding(
              padding: EdgeInsets.only(top: 5),
              child: Icon(Icons.chevron_right_rounded, size: 19, color: AppColors.textFaint),
            ),
          ],
        ),
      ),
    );
  }

  Widget _procsCard(HerbData herb) {
    return _sectionCard(
      title: '旧版炮制分项（兼容）',
      subtitle: '旧版本把少量药性记录挂在药材下的 proc_id 上；新版本请把炮制品建成独立药材（见“同组药材”卡片）。以下仅用于查看或清理升级前留下的旧分项记录。',
      trailing: _actionButton(Icons.add_rounded, '旧版分项', _addProc),
      child: herb.procs.isEmpty
          ? _emptyBlock('暂无炮制品分项；当前药性、定位与功效都记录在药材整体上（proc_id 为空）。')
          : Column(
              children: [
                for (final p in herb.procs) ...[
                  Builder(builder: (_) {
                    final scoped = herb.tags.where((e) => e.procId == p.id).length +
                        herb.loci.where((e) => e.procId == p.id).length +
                        herb.effects.where((e) => e.procId == p.id).length +
                        herb.guides.where((e) => e.procId == p.id).length;
                    return Container(
                      padding: const EdgeInsets.fromLTRB(12, 9, 6, 9),
                      decoration: BoxDecoration(color: AppColors.paper, borderRadius: BorderRadius.circular(11)),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Padding(
                            padding: EdgeInsets.only(top: 1),
                            child: Icon(Icons.layers_outlined, size: 17, color: AppColors.inkSoft),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  spacing: 7,
                                  runSpacing: 3,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Text(p.name, style: sansStyle(size: 14, weight: FontWeight.w600, color: AppColors.text, height: 1.45)),
                                    if (scoped > 0) Text('分项证据 $scoped 条', style: sansStyle(size: 11, color: AppColors.textMuted)),
                                  ],
                                ),
                                if (p.note != null && p.note!.isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 3),
                                    child: Text(p.note!, style: sansStyle(size: 12, color: AppColors.textMuted, height: 1.6)),
                                  ),
                              ],
                            ),
                          ),
                          _deleteButton(tooltip: '删除这个炮制品', onTap: () => _deleteProc(p)),
                        ],
                      ),
                    );
                  }),
                  const SizedBox(height: 7),
                ],
              ],
            ),
    );
  }

  Widget _refsCard(HerbData herb) {
    final used = herb.refsUsed;
    final byId = {for (final r in _refs) r.id: r};
    return _sectionCard(
      title: '文献出处',
      subtitle: '当前药材引用的全部出处。示例库的文献多为整理说明，不冒充逐字原典。',
      child: used.isEmpty
          ? _emptyBlock('尚未关联任何文献出处。')
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final ref in used)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 24,
                          height: 24,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(color: AppColors.paperDark, borderRadius: BorderRadius.circular(7)),
                          child: Text('${ref.id}', style: sansStyle(size: 11, weight: FontWeight.w600, color: AppColors.textMuted)),
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(byId[ref.id]?.title ?? ref.title, style: sansStyle(size: 12.8, weight: FontWeight.w500, color: AppColors.textSoft, height: 1.6)),
                              Builder(builder: (_) {
                                final full = byId[ref.id];
                                final meta = [if (full?.author != null) full!.author!, if (full?.era != null) '（${full!.era}）'].join();
                                if (meta.isEmpty) return const SizedBox.shrink();
                                return Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Text(meta, style: sansStyle(size: 11.2, color: AppColors.textFaint, height: 1.5)),
                                );
                              }),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                Text('出处备注与完整说明可在「文献与字典」中维护。', style: sansStyle(size: 11, color: AppColors.textFaint)),
              ],
            ),
    );
  }
}

class _QuickFact extends StatelessWidget {
  const _QuickFact({required this.label, required this.value, required this.valueColor, this.wide = false});
  final String label;
  final String value;
  final Color valueColor;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: wide ? 620 : 260),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: sansStyle(size: 10.8, weight: FontWeight.w600, color: AppColors.textFaint, height: 1.4).copyWith(letterSpacing: 1.0)),
          const SizedBox(height: 3),
          Text(value, style: sansStyle(size: 13, weight: FontWeight.w600, color: valueColor, height: 1.6)),
        ],
      ),
    );
  }
}

class _ManageEntry {
  const _ManageEntry({required this.id, required this.title, required this.subtitle});
  final int id;
  final String title;
  final String subtitle;
}

class _EvidenceManagerSheet extends StatefulWidget {
  const _EvidenceManagerSheet({required this.title, required this.entries, required this.emptyText, required this.onDelete});
  final String title;
  final List<_ManageEntry> entries;
  final String emptyText;
  final Future<void> Function(int id) onDelete;

  @override
  State<_EvidenceManagerSheet> createState() => _EvidenceManagerSheetState();
}

class _EvidenceManagerSheetState extends State<_EvidenceManagerSheet> {
  late List<_ManageEntry> _entries;
  int? _busyId;

  @override
  void initState() {
    super.initState();
    _entries = [...widget.entries];
  }

  Future<void> _delete(_ManageEntry entry) async {
    if (_busyId != null) return;
    final ok = await showConfirmDialog(
      context,
      title: '删除这条证据？',
      message: '${entry.title}\n\n只会移除这一条记录；同一药材的其他证据不受影响。',
      confirmLabel: '删除',
      danger: true,
    );
    if (!ok || !mounted) return;
    setState(() => _busyId = entry.id);
    try {
      await widget.onDelete(entry.id);
      if (mounted) {
        setState(() {
          _entries.removeWhere((e) => e.id == entry.id);
          _busyId = null;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() => _busyId = null);
        showSnack(context, error.toString(), error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.sizeOf(context).height * 0.74,
      decoration: const BoxDecoration(color: AppColors.paperLight, borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      child: SafeArea(
        top: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 10),
            Center(
              child: Container(width: 38, height: 4, decoration: BoxDecoration(color: AppColors.line, borderRadius: BorderRadius.circular(2))),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 14, 10, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(widget.title, style: serifStyle(size: 21, height: 1.35)),
                        const SizedBox(height: 3),
                        Text('共 ${_entries.length} 条记录 · 删除单条证据不会改动药材本身', style: sansStyle(size: 12, color: AppColors.textMuted)),
                      ],
                    ),
                  ),
                  IconButton(tooltip: '关闭', onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.close_rounded, color: AppColors.textMuted)),
                ],
              ),
            ),
            const SoftDivider(),
            Expanded(
              child: _entries.isEmpty
                  ? EmptyPane(icon: Icons.inbox_outlined, title: widget.emptyText, message: '关闭后可在详情页重新添加。')
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                      itemCount: _entries.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final e = _entries[index];
                        final busy = _busyId == e.id;
                        return Container(
                          padding: const EdgeInsets.fromLTRB(13, 10, 6, 10),
                          decoration: BoxDecoration(color: AppColors.paper, borderRadius: BorderRadius.circular(12)),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(e.title, style: sansStyle(size: 13.5, weight: FontWeight.w600, color: AppColors.text, height: 1.5)),
                                    if (e.subtitle.isNotEmpty) ...[
                                      const SizedBox(height: 3),
                                      Text(e.subtitle, style: sansStyle(size: 11.8, color: AppColors.textMuted, height: 1.6)),
                                    ],
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: '删除',
                                onPressed: busy ? null : () => _delete(e),
                                visualDensity: VisualDensity.compact,
                                icon: busy
                                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                                    : const Icon(Icons.delete_outline_rounded, size: 18, color: AppColors.textFaint),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
