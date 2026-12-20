import 'package:material_ui/material_ui.dart';
import 'package:flutter/semantics.dart';

import 'app.dart';
import 'app_state.dart';
import 'data/database.dart';
import 'data/repository.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Keep the accessibility tree enabled: it also makes the app legible to
  // screen readers and to end-to-end browser tests on CanvasKit.
  SemanticsBinding.instance.ensureSemantics();
  appState = AppState(AppRepository(AppDatabase()));
  appState.init();
  runApp(const BencaoApp());
}
