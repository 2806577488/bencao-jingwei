import 'package:material_ui/material_ui.dart';

import '../../app_state.dart';
import '../../data/models.dart';
import '../palette.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'herb_detail_page.dart';
import 'herb_edit_dialogs.dart';

class LibraryPage extends StatefulWidget {
  const LibraryPage({super.key});

  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<LibraryPage> {
  final TextEditingController _searchController = TextEditingController();
  List<HerbData> _all = [];
  List<String> _categories = [];
  bool _ready = false;
  String? _error;
  String _query = '';
  String _category = '全部';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _ready = false;
      _error = null;
    });
    try {
      final herbsFuture = appState.repo.allHerbs();
      final effectsFuture = appState.repo.effectDict();
      final herbs = await herbsFuture;
      final effects = await effectsFuture;
      if (!mounted) return;
      final cats = uniqueStrings(effects.map((e) => e.cat));
      cats.sort((a, b) {
        final ia = kEffectCategoryOrder.indexOf(a);
        final ib = kEffectCategoryOrder.indexOf(b);
        if (ia == -1 && ib == -1) return a.compareTo(b);
        if (ia == -1) return 1;
        if (ib == -1) return -1;
        return ia.compareTo(ib);
      });
      setState(() {
        _all = herbs;
        _categories = cats;
        _ready = true;
        if (_category != '全部' && !cats.contains(_category)) _category = '全部';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _ready = true;
      });
    }
  }

  List<HerbData> get _filtered {
    final q = _query.trim().toLowerCase();
    return [
      for (final h in _all)
        if ((_category == '全部' || h.distinctEffects.any((e) => e.cat == _category)) &&
            (q.isEmpty ||
                h.nameCn.toLowerCase().contains(q) ||
                (h.parentName ?? '').toLowerCase().contains(q) ||
                (h.latin ?? '').toLowerCase().contains(q) ||
                (h.family ?? '').toLowerCase().contains(q) ||
                h.aliases.any((a) => a.toLowerCase().contains(q)) ||
                h.distinctEffects.any((e) => e.label.toLowerCase().contains(q)) ||
                (h.indicationRaw ?? '').toLowerCase().contains(q)))
          h,
    ];
  }

  Future<void> _createHerb() async {
    final id = await showHerbBasicDialog(context);
    if (id != null && mounted) {
      await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => HerbDetailPage(herbId: id)));
    }
  }

  void _openHerb(int id) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => HerbDetailPage(herbId: id)));
  }

  void _clearFilters() {
    _searchController.clear();
    setState(() {
      _query = '';
      _category = '全部';
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) return const LoadingPane(message: '正在整理药材库…');
    if (_error != null) return ErrorPane(message: _error!, onRetry: _load);
    final filtered = _filtered;
    return Padding(
      padding: pagePadding(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PageHeader(
            kicker: '药材库 · MATERIA MEDICA',
            title: '药材库',
            subtitle: '本品、炮制品、地域/品种分列各占一个独立条目：各有自己的性味、功效与档案，可分别检索、对比与选入配药台。',
            action: ElevatedButton.icon(
              onPressed: _createHerb,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('新增药材'),
            ),
          ),
          const SizedBox(height: 18),
          _buildFilterBar(),
          const SizedBox(height: 11),
          Row(
            children: [
              Text.rich(
                TextSpan(
                  style: sansStyle(size: 12.5, color: AppColors.textMuted),
                  children: [
                    const TextSpan(text: '共 '),
                    TextSpan(text: '${filtered.length}', style: serifStyle(size: 18, color: AppColors.ink, height: 1.25)),
                    TextSpan(text: _query.trim().isEmpty && _category == '全部' ? ' 味药材' : ' 味符合条件（全部 ${_all.length} 味）'),
                  ],
                ),
              ),
              const Spacer(),
              Text('点击卡片查看完整证据链', style: sansStyle(size: 11.5, color: AppColors.textFaint)),
            ],
          ),
          const SizedBox(height: 11),
          Expanded(
            child: filtered.isEmpty
                ? Padding(
                    padding: const EdgeInsets.only(top: 26),
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: EmptyPane(
                        icon: Icons.search_off_rounded,
                        title: '没有找到符合条件的药材',
                        message: '可以换个关键词，或清除功效大类筛选。药材库中的示例数据可以自由补充与修订。',
                        action: OutlinedButton.icon(
                          onPressed: _clearFilters,
                          icon: const Icon(Icons.restart_alt_rounded, size: 17),
                          label: const Text('清除筛选'),
                        ),
                      ),
                    ),
                  )
                : LayoutBuilder(
                    builder: (context, constraints) {
                      final w = constraints.maxWidth;
                      final cols = w >= 1010 ? 3 : (w >= 650 ? 2 : 1);
                      final spacing = w >= 680 ? 14.0 : 12.0;
                      final itemWidth = (w - spacing * (cols - 1)) / cols;
                      final itemHeight = cols == 1 ? 174.0 : (itemWidth < 400 ? 200.0 : 178.0);
                      return GridView.builder(
                        key: PageStorageKey('library_grid_${cols}_${_query}_$_category'),
                        padding: const EdgeInsets.only(bottom: 14),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: cols,
                          mainAxisSpacing: spacing,
                          crossAxisSpacing: spacing,
                          childAspectRatio: itemWidth / itemHeight,
                        ),
                        itemCount: filtered.length,
                        itemBuilder: (context, i) => _LibraryHerbCard(
                          herb: filtered[i],
                          compact: cols == 1,
                          onTap: () => _openHerb(filtered[i].id),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterBar() {
    final search = TextField(
      controller: _searchController,
      onChanged: (v) => setState(() => _query = v),
      decoration: InputDecoration(
        hintText: '搜药名、别名、拉丁名、功效或主治…',
        prefixIcon: const Padding(
          padding: EdgeInsets.only(left: 4, right: 6),
          child: Icon(Icons.search_rounded, color: AppColors.inkSoft, size: 20),
        ),
        prefixIconConstraints: const BoxConstraints(minWidth: 40),
        suffixIcon: _query.isEmpty
            ? null
            : IconButton(
                tooltip: '清空关键词',
                onPressed: () {
                  _searchController.clear();
                  setState(() => _query = '');
                },
                icon: const Icon(Icons.close_rounded, size: 17, color: AppColors.textFaint),
              ),
        fillColor: AppColors.paper,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.inkSoft, width: 1.4)),
      ),
    );
    final category = DropdownButtonFormField<String>(
      key: const ValueKey('library_category'),
      initialValue: _category,
      isExpanded: true,
      dropdownColor: AppColors.paperLight,
      borderRadius: BorderRadius.circular(14),
      icon: const Icon(Icons.keyboard_arrow_down_rounded, color: AppColors.textMuted, size: 19),
      decoration: const InputDecoration(fillColor: AppColors.paper, labelText: '功效大类', contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 12)),
      items: [
        const DropdownMenuItem(value: '全部', child: Text('全部功效')),
        for (final c in _categories) DropdownMenuItem(value: c, child: Text(c)),
      ],
      onChanged: (v) => setState(() => _category = v ?? '全部'),
    );
    return PaperCard(
      padding: const EdgeInsets.all(11),
      child: MediaQuery.sizeOf(context).width >= 680
          ? Row(
              children: [
                Expanded(child: search),
                const SizedBox(width: 10),
                SizedBox(width: 170, child: category),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                search,
                const SizedBox(height: 8),
                category,
              ],
            ),
    );
  }
}

class _LibraryHerbCard extends StatelessWidget {
  const _LibraryHerbCard({required this.herb, required this.compact, required this.onTap});
  final HerbData herb;
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final effects = herb.distinctEffects;
    final shown = effects.take(3).toList();
    final nature = [...herb.qiLabels, ...herb.weiLabels];
    return PaperCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(16, 14, 14, 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: AppColors.inkMist, borderRadius: BorderRadius.circular(10)),
                child: Text(herb.nameCn.characters.first, style: serifStyle(size: 18, color: AppColors.ink, height: 1.1)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(herb.nameCn, maxLines: 1, overflow: TextOverflow.ellipsis, style: serifStyle(size: 18.5, height: 1.35)),
                        ),
                        if (herb.isVariant) ...[
                          const SizedBox(width: 6),
                          VariantBadge(herb: herb, fontSize: 10),
                        ],
                        if (herb.hasGuide) ...[
                          const SizedBox(width: 6),
                          const Tooltip(
                            message: '有引经 / 使药 / 药引记载',
                            child: Icon(Icons.alt_route_rounded, size: 15, color: AppColors.cinnabar),
                          ),
                        ],
                      ],
                    ),
                    if (herb.latin != null && herb.latin!.isNotEmpty) ...[
                      const SizedBox(height: 1),
                      Text(herb.latin!, maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: sansStyle(size: 11, color: AppColors.textMuted, height: 1.4).copyWith(fontStyle: FontStyle.italic)),
                    ] else if (herb.family != null && herb.family!.isNotEmpty) ...[
                      const SizedBox(height: 1),
                      Text(herb.family!, maxLines: 1, overflow: TextOverflow.ellipsis, style: sansStyle(size: 11, color: AppColors.textMuted, height: 1.4)),
                    ],
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, size: 18, color: AppColors.textFaint),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 5,
            runSpacing: 5,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final v in nature)
                TagBadge(
                  label: v,
                  background: const {'温', '热'}.contains(v) ? AppColors.cinnabarSoft : (const {'寒', '凉'}.contains(v) ? AppColors.blueSoft : AppColors.paperDark),
                  foreground: const {'温', '热'}.contains(v) ? AppColors.cinnabarDark : (const {'寒', '凉'}.contains(v) ? AppColors.blue : AppColors.textSoft),
                  fontSize: 11,
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                ),
              if (herb.organs.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(color: AppColors.inkMist, borderRadius: BorderRadius.circular(7)),
                  child: Text('归 ${herb.organs.take(5).join('、')}${herb.organs.length > 5 ? '…' : ''}',
                      style: sansStyle(size: 11, weight: FontWeight.w500, color: AppColors.ink, height: 1.35)),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final e in shown)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                  decoration: BoxDecoration(color: effectAccent(e.cat).withValues(alpha: 0.09), borderRadius: BorderRadius.circular(7)),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(e.label, style: sansStyle(size: 11.6, weight: FontWeight.w500, color: AppColors.text, height: 1.35)),
                      const SizedBox(width: 5),
                      LevelDots(lv: e.lv, showLabel: false, size: 5.3, gap: 2),
                    ],
                  ),
                ),
              if (effects.isEmpty)
                Text('暂无功效词条', style: sansStyle(size: 11.5, color: AppColors.textFaint)),
              if (effects.length > shown.length)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text('+${effects.length - shown.length}', style: sansStyle(size: 11, color: AppColors.textFaint)),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
