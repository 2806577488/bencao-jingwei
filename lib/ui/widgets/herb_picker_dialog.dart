import 'package:material_ui/material_ui.dart';

import '../../data/herb_classes.dart';
import '../../data/herb_safety.dart';
import '../../data/models.dart';
import '../theme.dart';
import 'common.dart';

class _ClassPreset {
  const _ClassPreset(this.key, this.label, {this.chapter, this.section});
  final String key;
  final String label;
  final String? chapter;
  final String? section;
}

const _classPresets = <_ClassPreset>[
  _ClassPreset('all', '全部'),
  _ClassPreset('qi', '补气药', section: '补气药'),
  _ClassPreset('blood', '补血药', section: '补血药'),
  _ClassPreset('yin', '补阴药', section: '补阴药'),
  _ClassPreset('yang', '补阳药', section: '补阳药'),
  _ClassPreset('clear_heat', '清热药', chapter: '清热药'),
  _ClassPreset('damp', '利湿药', chapter: '利水渗湿药'),
  _ClassPreset('aromatic_damp', '化湿药', chapter: '化湿药'),
  _ClassPreset('qi_regulate', '理气药', chapter: '理气药'),
  _ClassPreset('blood_move', '活血药', chapter: '活血化瘀药'),
  _ClassPreset('phlegm', '化痰止咳药', chapter: '化痰止咳平喘药'),
  _ClassPreset('calm', '安神药', chapter: '安神药'),
  _ClassPreset('release_exterior', '解表药', chapter: '解表药'),
  _ClassPreset('warm_interior', '温里药', chapter: '温里药'),
  _ClassPreset('astringe', '收涩药', chapter: '收涩药'),
  _ClassPreset('digest', '消食药', chapter: '消食药'),
  _ClassPreset('stop_bleeding', '止血药', chapter: '止血药'),
  _ClassPreset('calm_liver', '平肝息风药', chapter: '平肝息风药'),
  _ClassPreset('wind_damp', '祛风湿药', chapter: '祛风湿药'),
  _ClassPreset('orifice', '开窍药', chapter: '开窍药'),
];

/// Searchable picker for 400+ herbs (used by 反佐主药 / 配药台加药), with
/// optional textbook chapter/section filtering (e.g. 补气药 → 15 herbs).
class HerbPickerDialog extends StatefulWidget {
  const HerbPickerDialog({
    super.key,
    required this.herbs,
    this.existingIds = const {},
    this.title = '选择药材',
    this.subtitle,
    this.hintText = '搜药名、别名、拉丁名，或药类（如补气）…',
  });

  final List<HerbData> herbs;
  final Set<int> existingIds;
  final String title;
  final String? subtitle;
  final String hintText;

  @override
  State<HerbPickerDialog> createState() => _HerbPickerDialogState();
}

class _HerbPickerDialogState extends State<HerbPickerDialog> {
  String _query = '';
  String _classKey = 'all';

  _ClassPreset get _preset => _classPresets.firstWhere((p) => p.key == _classKey, orElse: () => _classPresets.first);

  bool _classMatches(HerbData h) {
    final p = _preset;
    if (p.key == 'all') return true;
    if (p.section != null) return kHerbSections[h.nameCn] == p.section;
    return kHerbChapters[h.nameCn] == p.chapter;
  }

  List<HerbData> get _filtered {
    final q = _query.trim().toLowerCase();
    return widget.herbs.where((h) {
      if (!_classMatches(h)) return false;
      if (q.isEmpty) return true;
      return [
        h.nameCn,
        h.parentName ?? '',
        h.variantKindLabel,
        h.latin ?? '',
        h.family ?? '',
        kHerbChapters[h.nameCn] ?? '',
        kHerbSections[h.nameCn] ?? '',
        ...h.aliases,
      ].join(' ').toLowerCase().contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final list = _filtered;
    final preset = _preset;
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      backgroundColor: AppColors.paperLight,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 590, maxHeight: MediaQuery.sizeOf(context).height * 0.84),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(child: Text(widget.title, style: serifStyle(size: 22, height: 1.35))),
                  IconButton(tooltip: '关闭', onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.close_rounded)),
                ],
              ),
              Text(
                widget.subtitle ?? '药库共 ${widget.herbs.length} 条（含炮制品、地域/品种分列）· 当前 ${list.length} 条${preset.key == 'all' ? '' : ' · 药类：${preset.label}'}',
                style: sansStyle(size: 12, color: AppColors.textMuted, height: 1.5),
              ),
              const SizedBox(height: 10),
              TextField(
                autofocus: true,
                onChanged: (v) => setState(() => _query = v),
                style: sansStyle(size: 13.5),
                decoration: InputDecoration(hintText: widget.hintText, prefixIcon: const Icon(Icons.search_rounded, size: 20)),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(Icons.category_outlined, size: 15, color: AppColors.textMuted),
                  const SizedBox(width: 5),
                  Text('按药类找', style: sansStyle(size: 11.5, weight: FontWeight.w600, color: AppColors.textMuted, height: 1.4)),
                  const SizedBox(width: 6),
                  Text('来自教材章节分类，点击后再搜可叠加', style: sansStyle(size: 11, color: AppColors.textFaint, height: 1.4)),
                ],
              ),
              const SizedBox(height: 6),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final p in _classPresets)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: FilterPill(
                          label: p.label,
                          dense: true,
                          accent: AppColors.ink,
                          selected: _classKey == p.key,
                          onTap: () => setState(() => _classKey = p.key),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: list.isEmpty
                    ? EmptyPane(
                        icon: Icons.search_off_rounded,
                        title: preset.key == 'all' ? '药库里没有这一味' : '这个药类下没有匹配的药材',
                        message: preset.key == 'all'
                            ? '可以换个关键词，或先到药材库新增该药。'
                            : '可以切回「全部」、换个关键词，或先到药材库新增该药。',
                      )
                    : ListView.separated(
                        itemCount: list.length,
                        separatorBuilder: (_, _) => const Divider(height: 1, color: AppColors.lineSoft),
                        itemBuilder: (_, i) {
                          final h = list[i];
                          final already = widget.existingIds.contains(h.id);
                          final qiWei = [...h.qiLabels, ...h.weiLabels].join('、');
                          final effects = h.distinctEffects.take(3).map((e) => e.label).join('、');
                          return InkWell(
                            onTap: already ? null : () => Navigator.of(context).pop(h),
                            child: Opacity(
                              opacity: already ? 0.55 : 1,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Wrap(
                                            spacing: 7,
                                            runSpacing: 2,
                                            crossAxisAlignment: WrapCrossAlignment.center,
                                            children: [
                                              Text(h.nameCn, style: serifStyle(size: 17.5, height: 1.3)),
                                              if (h.isVariant) VariantBadge(herb: h, fontSize: 10),
                                              if (already)
                                                const TagBadge(label: '已在方中', background: AppColors.paperDark, foreground: AppColors.textMuted, fontSize: 10, padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2)),
                                              if (h.duLabels.any((d) => d != '无毒'))
                                                TagBadge(label: h.duLabels.join('、'), background: AppColors.dangerSoft, foreground: AppColors.danger, fontSize: 10, padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2)),
                                              if (h.hasGuide)
                                                const TagBadge(label: '有引经记载', icon: Icons.alt_route_rounded, background: AppColors.jadeSoft, foreground: AppColors.jade, fontSize: 10, padding: EdgeInsets.symmetric(horizontal: 5, vertical: 2)),
                                              if (safetyNoteForHerb(h.nameCn, h.parentName) != null)
                                                const TagBadge(label: '肝损伤风险', icon: Icons.warning_amber_rounded, background: AppColors.dangerSoft, foreground: AppColors.danger, fontSize: 10, padding: EdgeInsets.symmetric(horizontal: 5, vertical: 2)),
                                            ],
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            '${h.isVariant && h.parentName != null ? '同组：${h.parentName} · ' : ''}$qiWei · 归 ${h.organs.join('、')}${effects.isEmpty ? '' : ' · $effects'}',
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: sansStyle(size: 11.6, color: AppColors.textMuted, height: 1.5),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Icon(already ? Icons.check_circle_outline_rounded : Icons.add_circle_outline_rounded, size: 21, color: already ? AppColors.textFaint : AppColors.inkSoft),
                                  ],
                                ),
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
