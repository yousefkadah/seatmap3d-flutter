part of 'seatmap3d_widget.dart';

/// Switches the language, theme or brand colour of a [SeatMap3D], or clears the buyer's
/// selection, without reloading it.
///
/// ```dart
/// final seats = SeatMap3DController();
/// SeatMap3D(controller: seats, ...);
/// seats.setLang(SeatMap3DLang.en);
/// ```
///
/// Calls made before the widget has loaded are delivered once it is ready; only the latest call
/// of each kind is kept.
class SeatMap3DController {
  Future<void> Function(String script)? _run;
  final Map<String, String> _pending = {};
  SeatMap3DLang? _shownLang;
  SeatMap3DTheme? _shownTheme;

  /// The brand colour the widget shows, as `#rrggbb`; null: the site's colour from the dashboard.
  String? _shownAccent;

  /// Whether the widget's page is loaded, so calls run right away.
  bool get isAttached => _run != null;

  Future<void> setLang(SeatMap3DLang lang) {
    _shownLang = lang;
    return _send('setLang', setLangScript(lang));
  }

  Future<void> setTheme(SeatMap3DTheme theme) {
    _shownTheme = theme;
    return _send('setTheme', setThemeScript(theme));
  }

  /// Your brand colour for the widget's buttons, links and highlights (alpha is dropped), or null
  /// to go back to the colour set for the site in the SeatMap3D dashboard.
  Future<void> setAccent(Color? accent) {
    final hex = accent == null ? null : accentHex(accent);
    _shownAccent = hex;
    return _send('setAccent', setAccentScript(hex));
  }

  Future<void> clearSelection() => _send('clearSelection', clearSelectionScript());

  Future<void> _send(String kind, String script) {
    final run = _run;
    if (run != null) return run(script);
    _pending
      ..remove(kind)
      ..[kind] = script;
    return Future<void>.value();
  }

  /// The page is ready: run what is waiting, then run calls as they come.
  void _attach(Future<void> Function(String script) run) {
    _run = run;
    final queued = _pending.values.toList();
    _pending.clear();
    for (final script in queued) {
      run(script).ignore();
    }
  }

  /// A new page is loading (or the widget is gone): forget the old page and what waited for it.
  void _reset({SeatMap3DLang? lang, SeatMap3DTheme? theme, String? accent}) {
    _run = null;
    _pending.clear();
    _shownLang = lang;
    _shownTheme = theme;
    _shownAccent = accent;
  }

  /// This controller replaces [previous] on a widget.
  void _takeOver(SeatMap3DController previous) {
    _reset(lang: previous._shownLang, theme: previous._shownTheme, accent: previous._shownAccent);
    previous._reset();
  }

  /// Runs calls with [run], as the widget does once its page is ready. For tests.
  @visibleForTesting
  void debugAttach(Future<void> Function(String script) run) => _attach(run);
}
