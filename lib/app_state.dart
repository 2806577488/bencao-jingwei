import 'package:flutter/foundation.dart';

import 'data/models.dart';
import 'data/repository.dart';

enum AppSection { dashboard, search, guided, compat, composer, formulas, library, dictionary }

class AppState extends ChangeNotifier {
  AppState(this.repo);

  final AppRepository repo;
  bool ready = false;
  String? startupError;
  AppSection section = AppSection.dashboard;
  HerbFilter searchFilter = HerbFilter();
  int searchRevision = 0;
  int? compatPrincipalId;
  String dictionaryTab = 'tags';
  FormulaDraft? formulaDraft;
  int composerRevision = 0;
  int? readerFormulaId;
  int dataVersion = 0;
  bool _started = false;

  String get storageLabel => repo.db.storageLabel;

  Future<void> init() async {
    if (_started) return;
    _started = true;
    ready = false;
    startupError = null;
    notifyListeners();
    try {
      await repo.db.open();
      ready = true;
    } catch (error) {
      startupError = error.toString();
    }
    _started = false;
    notifyListeners();
  }

  void navigate(AppSection target) {
    if (section == target) return;
    section = target;
    notifyListeners();
  }

  void openSearch([HerbFilter? preset]) {
    if (preset != null) searchFilter = preset;
    searchRevision++;
    section = AppSection.search;
    notifyListeners();
  }

  void openGuided() {
    section = AppSection.guided;
    notifyListeners();
  }

  void openCompatibility([int? herbId]) {
    if (herbId != null) compatPrincipalId = herbId;
    section = AppSection.compat;
    notifyListeners();
  }

  void openLibrary() {
    section = AppSection.library;
    notifyListeners();
  }

  /// Loads a base/custom formula into the 配药台 draft and switches to it.
  void openComposerWithDraft(FormulaDraft draft) {
    formulaDraft = draft;
    composerRevision++;
    section = AppSection.composer;
    notifyListeners();
  }

  /// Switches to 读方, optionally selecting a formula.
  void openFormulaReader([int? formulaId]) {
    if (formulaId != null) readerFormulaId = formulaId;
    section = AppSection.formulas;
    notifyListeners();
  }

  void openDictionary() {
    section = AppSection.dictionary;
    notifyListeners();
  }

  /// Call after any persisted mutation so visible pages re-query SQLite.
  void bumpData() {
    dataVersion++;
    notifyListeners();
  }
}

late AppState appState;
