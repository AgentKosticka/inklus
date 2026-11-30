// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../logic/canvas_controller.dart';
import '../../models/stroke.dart';

/// Physical keyboard shortcuts for the notebook editor.
///
/// | Keys | Action |
/// |---|---|
/// | Ctrl+Z / Ctrl+Shift+Z / Ctrl+Y | Undo or redo |
/// | Ctrl+C / Ctrl+X / Ctrl+V / Ctrl+D | Copy, cut, paste, or duplicate the selection |
/// | Ctrl+A / Ctrl+S / Ctrl+F | Select all, save, or search the note |
/// | F5 / F11 | Enter presentation mode. Press Esc to exit. |
/// | [ / ] | Decrease or increase pen width |
/// | Delete / Backspace | Delete the selection |
/// | Esc | Clear the selection |
/// | P / H / E / L / T / V | Pen, highlighter, eraser, lasso, text, or move |
/// | Page Up / Page Down | Previous or next page |
/// | Ctrl+B / Ctrl+G | Bookmark or go to a page |
/// | Ctrl++ / Ctrl+- / Ctrl+0 | Zoom in, zoom out, or fit the page |
abstract final class EditorShortcuts {
  /// Handles [event] and returns `handled` for a recognized shortcut.
  ///
  /// [onGoToPage] opens the editor's page navigation dialog.
  static KeyEventResult handle(
    KeyEvent event,
    CanvasController c, {
    VoidCallback? onGoToPage,
    VoidCallback? onSearch,
  }) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final keyboard = HardwareKeyboard.instance;
    final ctrl = keyboard.isControlPressed || keyboard.isMetaPressed;
    final shift = keyboard.isShiftPressed;
    final key = event.logicalKey;

    bool done(void Function() action) {
      action();
      return true;
    }

    final handled = switch (key) {
      _ when ctrl && key == LogicalKeyboardKey.keyZ && !shift =>
        done(() => c.canUndo ? c.undo() : null),
      _ when ctrl &&
              ((key == LogicalKeyboardKey.keyZ && shift) || key == LogicalKeyboardKey.keyY) =>
        done(() => c.canRedo ? c.redo() : null),
      _ when ctrl && key == LogicalKeyboardKey.keyC => done(c.copySelectedStrokes),
      _ when ctrl && key == LogicalKeyboardKey.keyX => done(c.cutSelectedStrokes),
      _ when ctrl && key == LogicalKeyboardKey.keyV => done(c.pasteStrokes),
      _ when ctrl && key == LogicalKeyboardKey.keyA && !_typingText() => done(c.selectAll),
      _ when ctrl && key == LogicalKeyboardKey.keyS => done(() => unawaited(c.flush())),
      _ when ctrl && key == LogicalKeyboardKey.keyF && onSearch != null => done(onSearch),
      LogicalKeyboardKey.f5 || LogicalKeyboardKey.f11 => done(c.togglePresentationMode),
      LogicalKeyboardKey.escape when c.presentationMode && !c.hasLassoSelection =>
        done(c.togglePresentationMode),
      _ when ctrl && key == LogicalKeyboardKey.keyD => done(c.duplicateSelectedStrokes),
      _ when ctrl && key == LogicalKeyboardKey.keyB => done(c.toggleBookmark),
      _ when ctrl && key == LogicalKeyboardKey.keyG && onGoToPage != null => done(onGoToPage),
      _ when ctrl && (key == LogicalKeyboardKey.equal || key == LogicalKeyboardKey.add ||
              key == LogicalKeyboardKey.numpadAdd) =>
        done(() => c.zoomAt(1.25, _center(c), c.viewportSize)),
      _ when ctrl && (key == LogicalKeyboardKey.minus || key == LogicalKeyboardKey.numpadSubtract) =>
        done(() => c.zoomAt(0.8, _center(c), c.viewportSize)),
      _ when ctrl && (key == LogicalKeyboardKey.digit0 || key == LogicalKeyboardKey.numpad0) =>
        done(() => c.fitView(c.viewportSize)),
      LogicalKeyboardKey.pageDown => done(c.nextPage),
      LogicalKeyboardKey.pageUp => done(c.previousPage),
      LogicalKeyboardKey.delete || LogicalKeyboardKey.backspace
          when c.hasLassoSelection =>
        done(c.deleteSelectedStrokes),
      LogicalKeyboardKey.escape => done(c.clearLassoSelection),
      _ when !ctrl && !_typingText() && key == LogicalKeyboardKey.bracketLeft =>
        done(() => c.setToolSize(c.toolSize * 0.8)),
      _ when !ctrl && !_typingText() && key == LogicalKeyboardKey.bracketRight =>
        done(() => c.setToolSize(c.toolSize * 1.25)),
      _ when !ctrl && !_typingText() => _toolKey(key, c),
      _ => false,
    };
    return handled ? KeyEventResult.handled : KeyEventResult.ignored;
  }

  /// A letter's keys to change tools.
  static bool _toolKey(LogicalKeyboardKey key, CanvasController c) {
    final tool = switch (key) {
      LogicalKeyboardKey.keyP => ToolType.pen,
      LogicalKeyboardKey.keyH => ToolType.highlighter,
      LogicalKeyboardKey.keyE => ToolType.eraser,
      LogicalKeyboardKey.keyL => ToolType.lasso,
      LogicalKeyboardKey.keyT => ToolType.text,
      LogicalKeyboardKey.keyV => ToolType.select,
      _ => null,
    };
    if (tool == null) return false;
    c.setTool(tool);
    return true;
  }

  /// true if the focus is in a text field: then the letters are text, and they are not shortcuts.
  static bool _typingText() {
    final ctx = FocusManager.instance.primaryFocus?.context;
    return ctx != null && ctx.findAncestorWidgetOfExactType<EditableText>() != null;
  }

  static Offset _center(CanvasController c) =>
      Offset(c.viewportSize.width / 2, c.viewportSize.height / 2);
}
