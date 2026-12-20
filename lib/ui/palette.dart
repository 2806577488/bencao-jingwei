import 'package:material_ui/material_ui.dart';

import 'theme.dart';

const kEffectCategoryOrder = [
  '清热', '解表', '补虚', '温里', '祛湿', '理气', '活血', '化痰止咳', '安神', '平肝息风',
  '开窍', '收涩', '泻下', '消食', '驱虫', '祛风湿', '止血', '其他',
];

const _effectAccents = <String, Color>{
  '清热': AppColors.cinnabar,
  '解表': AppColors.blue,
  '补虚': AppColors.amber,
  '温里': Color(0xFFA24B2D),
  '祛湿': Color(0xFF3E7A86),
  '理气': AppColors.jade,
  '活血': AppColors.plum,
  '化痰止咳': Color(0xFF567A4E),
  '安神': Color(0xFF655490),
  '平肝息风': Color(0xFF2E7775),
  '开窍': Color(0xFF87672A),
  '收涩': Color(0xFF7A6047),
  '泻下': Color(0xFF8A5A2B),
  '消食': Color(0xFF96693B),
  '驱虫': Color(0xFF6F7B34),
  '祛风湿': Color(0xFF526F5B),
  '止血': AppColors.cinnabarDark,
  '其他': AppColors.textSoft,
};

Color effectAccent(String cat) => _effectAccents[cat] ?? AppColors.inkSoft;

Color tagAccent(String cat) {
  return switch (cat) {
    'qi' || 'wei' => AppColors.amber,
    'du' => AppColors.cinnabar,
    'zoushou' || 'dingzoupo' || 'li' => AppColors.jade,
    'zaorun' => AppColors.blue,
    'qingzhong' => AppColors.plum,
    _ => AppColors.inkSoft,
  };
}
