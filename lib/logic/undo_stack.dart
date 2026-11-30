// SPDX-License-Identifier: GPL-3.0-or-later
import '../models/construction.dart';
import '../models/image_item.dart';
import '../models/stroke.dart';
import '../models/text_item.dart';

/// A reversible action about the page.
///
/// Undo = remove [strokesAdded]/[imagesAdded]/[textItemsAdded] and restore
/// [strokesRemoved]/[imagesRemoved]/[textItemsRemoved]Redo = inverse operation.
///
/// The ** order ** (z-order) remains: - if an added item has the same id as a removed item (move,
///   To transform, edit), replaced with its same place.
/// - [strokesRemovedAt]/[strokesAddedAt] (optional) they keep their positions
///   to re-insert (draft, remove selection).
class CanvasAction {
  final List<Stroke> strokesAdded;
  final List<Stroke> strokesRemoved;
  final List<ImageItem> imagesAdded;
  final List<ImageItem> imagesRemoved;
  final List<TextItem> textItemsAdded;
  final List<TextItem> textItemsRemoved;

  /// Indices of [strokesRemoved] The list of actions and their contents and their contents and
  /// their contents and their contents and their contents and their contents.
  final List<int>? strokesRemovedAt;

  /// Indices of [strokesAdded] The list after the action.
  final List<int>? strokesAddedAt;

  final List<Construction>? geometryBefore, geometryAfter;

  const CanvasAction({
    this.geometryBefore, this.geometryAfter,
    this.strokesAdded = const [],
    this.strokesRemoved = const [],
    this.imagesAdded = const [],
    this.imagesRemoved = const [],
    this.textItemsAdded = const [],
    this.textItemsRemoved = const [],
    this.strokesRemovedAt,
    this.strokesAddedAt,
  });

  /// Building the action that leads [before] a [after] (same list of strokes before and after),
  /// saving only what changed and their positions. Or (N) using instance identity.
  factory CanvasAction.strokeDiff(List<Stroke> before, List<Stroke> after, {List<Construction>? geometryBefore, List<Construction>? geometryAfter}) {
    final beforeSet = Set<Stroke>.identity()..addAll(before);
    final afterSet = Set<Stroke>.identity()..addAll(after);
    final removed = <Stroke>[];
    final removedAt = <int>[];
    for (var i = 0; i < before.length; i++) {
      if (!afterSet.contains(before[i])) {
        removed.add(before[i]);
        removedAt.add(i);
      }
    }
    final added = <Stroke>[];
    final addedAt = <int>[];
    for (var i = 0; i < after.length; i++) {
      if (!beforeSet.contains(after[i])) {
        added.add(after[i]);
        addedAt.add(i);
      }
    }
    return CanvasAction(
      geometryBefore: geometryBefore, geometryAfter: geometryAfter,
      strokesRemoved: removed,
      strokesRemovedAt: removedAt,
      strokesAdded: added,
      strokesAddedAt: addedAt,
    );
  }

  bool get isEmpty =>
      geometryBefore == null && strokesAdded.isEmpty &&
      strokesRemoved.isEmpty &&
      imagesAdded.isEmpty &&
      imagesRemoved.isEmpty &&
      textItemsAdded.isEmpty &&
      textItemsRemoved.isEmpty;
}

/// Redo / Redo with stock top.
class UndoStack {
  final List<CanvasAction> _undo = [];
  final List<CanvasAction> _redo = [];
  final int maxDepth;

  UndoStack({this.maxDepth = 60});

  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;

  void push(CanvasAction action) {
    if (action.isEmpty) return;
    _undo.add(action);
    if (_undo.length > maxDepth) _undo.removeAt(0);
    _redo.clear();
  }

  CanvasAction? undo() {
    if (_undo.isEmpty) return null;
    final action = _undo.removeLast();
    _redo.add(action);
    return action;
  }

  CanvasAction? redo() {
    if (_redo.isEmpty) return null;
    final action = _redo.removeLast();
    _undo.add(action);
    return action;
  }

  void clear() {
    _undo.clear();
    _redo.clear();
  }
}

/// Take it off. [remove] of [list] and puts [add] keeping order: - with [addAt]: each item shall be
/// inserted into its (ascending) index, - without [addAt]: an item with the same id that a removed
/// person occupies his or her
///   The remaining place and place are added at the end.
///
/// The comparison of [remove] That's an instance name.
void applyOrderedSwap<T extends Object>(
  List<T> list, {
  required List<T> remove,
  required List<T> add,
  List<int>? addAt,
  required String Function(T) idOf,
}) {
  final removeSet = Set<T>.identity()..addAll(remove);
  if (addAt != null && addAt.length == add.length) {
    list.removeWhere(removeSet.contains);
    final order = List<int>.generate(add.length, (i) => i)
      ..sort((a, b) => addAt[a].compareTo(addAt[b]));
    for (final i in order) {
      list.insert(addAt[i].clamp(0, list.length), add[i]);
    }
    return;
  }
  final pending = <String, T>{for (final a in add) idOf(a): a};
  for (var i = 0; i < list.length; i++) {
    final item = list[i];
    if (!removeSet.contains(item)) continue;
    final replacement = pending.remove(idOf(item));
    if (replacement != null) {
      list[i] = replacement;
      removeSet.remove(item);
    }
  }
  if (removeSet.isNotEmpty) list.removeWhere(removeSet.contains);
  // He adds those who did not replace anything, in his original order.
  for (final a in add) {
    if (pending.containsKey(idOf(a))) list.add(a);
  }
}
