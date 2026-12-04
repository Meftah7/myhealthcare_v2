import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di.dart';
import '../../auth/application/session.dart';
import '../domain/patient_catalog.dart';

typedef HomeShortcutState = ({
  List<CatalogItem> items,
  bool editing,
  bool saving,
});

final homeShortcutsProvider =
    NotifierProvider<HomeShortcuts, HomeShortcutState>(HomeShortcuts.new);

class HomeShortcuts extends Notifier<HomeShortcutState> {
  static final _itemsById = {
    for (final item in [
      ...PatientCatalog.quickTools,
      ...PatientCatalog.services,
      ...PatientCatalog.promotions,
      ...PatientCatalog.quickAccess.values.expand((group) => group),
    ])
      item.id: item,
  };

  String? _key;

  @override
  HomeShortcutState build() {
    final userId = ref.watch(currentUserProvider.select((user) => user?.id));
    final prefs = ref.watch(sharedPreferencesProvider);
    final key = _key = userId == null ? null : 'ui.homeShortcuts.$userId';
    final ids = key == null ? null : prefs.getStringList(key);
    final items = ids == null
        ? PatientCatalog.quickTools
        : [
            for (final id in ids.toSet())
              if (_itemsById[id] case final item?) item,
          ];
    return (items: List.unmodifiable(items), editing: false, saving: false);
  }

  void startEditing() {
    if (_key == null || state.editing) return;
    state = (items: state.items, editing: true, saving: false);
  }

  void setPinned(CatalogItem item, {required bool pinned}) {
    if (!state.editing ||
        state.saving ||
        state.items.contains(item) == pinned) {
      return;
    }
    final items = pinned
        ? [...state.items, item]
        : state.items.where((shortcut) => shortcut != item);
    state = (items: List.unmodifiable(items), editing: true, saving: false);
  }

  Future<bool> save() async {
    final key = _key;
    if (key == null || !state.editing || state.saving) return false;
    final saving = (items: state.items, editing: true, saving: true);
    state = saving;
    var saved = false;
    try {
      saved = await ref
          .read(sharedPreferencesProvider)
          .setStringList(key, saving.items.map((item) => item.id).toList());
    } on Object {
      // Keep the draft available so the patient can retry.
    }
    if (state == saving) {
      state = (items: saving.items, editing: !saved, saving: false);
    }
    return saved;
  }
}
