import 'package:material_ui/material_ui.dart';

import 'app_state.dart';
import 'ui/shell.dart';
import 'ui/theme.dart';
import 'ui/widgets/common.dart';

class BencaoApp extends StatelessWidget {
  const BencaoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '本草经纬 · 中医方药知识库',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: const StartupGate(),
    );
  }
}

class StartupGate extends StatelessWidget {
  const StartupGate({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: appState,
      builder: (context, _) {
        if (appState.ready) return const HomeShell();
        return _StartupScreen(error: appState.startupError, onRetry: appState.init);
      },
    );
  }
}

class _StartupScreen extends StatelessWidget {
  const _StartupScreen({this.error, required this.onRetry});
  final String? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.inkDeep,
      body: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0.6, -0.7),
                  radius: 1.5,
                  colors: [AppColors.inkSoft.withValues(alpha: 0.7), AppColors.inkDeep],
                ),
              ),
            ),
          ),
          Center(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SealMark(size: 76, char: '本', color: AppColors.cinnabar),
                  const SizedBox(height: 24),
                  Text('本草经纬', style: serifStyle(size: 38, color: AppColors.paperLight, height: 1.2)),
                  const SizedBox(height: 10),
                  Text('性味归经 · 组合检索 · 方药知识库',
                      style: sansStyle(size: 13.5, color: AppColors.paperLight.withValues(alpha: 0.62), height: 1.6)),
                  const SizedBox(height: 34),
                  if (error == null) ...[
                    const SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 2.4, color: AppColors.gold)),
                    const SizedBox(height: 14),
                    Text('正在展开你的本地药典…', style: sansStyle(size: 12.5, color: AppColors.paperLight.withValues(alpha: 0.55))),
                  ] else ...[
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 480),
                      child: Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(color: AppColors.paperLight.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(16)),
                        child: Column(
                          children: [
                            const Icon(Icons.error_outline_rounded, color: AppColors.paperLight, size: 28),
                            const SizedBox(height: 10),
                            Text('本地数据库未能打开', style: serifStyle(size: 18, color: AppColors.paperLight)),
                            const SizedBox(height: 8),
                            Text(error!, textAlign: TextAlign.center, style: sansStyle(size: 12.5, color: AppColors.paperLight.withValues(alpha: 0.66), height: 1.6)),
                            const SizedBox(height: 16),
                            OutlinedButton.icon(
                              onPressed: onRetry,
                              style: OutlinedButton.styleFrom(foregroundColor: AppColors.paperLight, side: BorderSide(color: AppColors.paperLight.withValues(alpha: 0.4))),
                              icon: const Icon(Icons.refresh_rounded, size: 18),
                              label: const Text('重新尝试'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
