import 'dart:ui' show Color;

import 'package:flutter_test/flutter_test.dart';
import 'package:seatmap3d/seatmap3d.dart';
import 'package:seatmap3d/src/bridge.dart';

void main() {
  test('command scripts call the host page and end in true', () {
    expect(setLangScript(SeatMap3DLang.ar), 'window.SeatMap3DHost&&window.SeatMap3DHost.setLang("ar");true;');
    expect(setThemeScript(SeatMap3DTheme.dark), 'window.SeatMap3DHost&&window.SeatMap3DHost.setTheme("dark");true;');
    expect(clearSelectionScript(), 'window.SeatMap3DHost&&window.SeatMap3DHost.clearSelection();true;');
    expect(setAccentScript('#0b5fff'), 'window.SeatMap3DHost&&window.SeatMap3DHost.setAccent("#0b5fff");true;');
    expect(setAccentScript(null), 'window.SeatMap3DHost&&window.SeatMap3DHost.setAccent(null);true;');
    expect(commandScript('setLang', '</script>'), r'window.SeatMap3DHost&&window.SeatMap3DHost.setLang("\u003c/script>");true;');
  });

  test('every language and theme has its script', () {
    for (final lang in SeatMap3DLang.values) {
      expect(setLangScript(lang), contains('setLang("${lang.code}")'));
    }
    for (final theme in SeatMap3DTheme.values) {
      expect(setThemeScript(theme), contains('setTheme("${theme.code}")'));
    }
  });

  test('calls wait for the page, keeping the latest of each kind in order', () async {
    final controller = SeatMap3DController();
    final ran = <String>[];
    await controller.setLang(SeatMap3DLang.en);
    await controller.clearSelection();
    await controller.setLang(SeatMap3DLang.he);
    expect(controller.isAttached, isFalse);
    expect(ran, isEmpty);

    controller.debugAttach((script) async => ran.add(script));
    expect(controller.isAttached, isTrue);
    expect(ran, [clearSelectionScript(), setLangScript(SeatMap3DLang.he)]);

    await controller.setTheme(SeatMap3DTheme.light);
    await controller.clearSelection();
    await controller.setAccent(const Color(0xFF0B5FFF));
    expect(ran.sublist(2), [setThemeScript(SeatMap3DTheme.light), clearSelectionScript(), setAccentScript('#0b5fff')]);
  });

  test('errors from the WebView reach the caller once attached', () async {
    final controller = SeatMap3DController()..debugAttach((script) async => throw StateError('no page'));
    expect(controller.clearSelection(), throwsStateError);
  });
}
