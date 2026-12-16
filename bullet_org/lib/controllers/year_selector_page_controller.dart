import 'package:bullet_org/stores/entry_archive_store.dart';
import 'package:material_ui/material_ui.dart';

class YearSelectorPageController extends ChangeNotifier {
  YearSelectorPageController({ required this._store, }) {
    _store.addListener(_handleStoreChanged);
  }

  final EntryArchiveStore _store;

  List<String> get years => _store.years;
  bool get isLoading => _store.isLoading;
  String? get error => _store.error;

  Future<void> retryLoad() => _store.loadData(forceReload: true);

  void _handleStoreChanged() {
    notifyListeners();
  }

  @override
  void dispose() {
    _store.removeListener(_handleStoreChanged);
    super.dispose();
  }
}