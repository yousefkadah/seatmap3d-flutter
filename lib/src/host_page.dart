// The host page: a small HTML document that the WebView loads with the partner's registered
// origin as its base URL. It runs the embed's own render(), so the widget URL, the `origin`
// parameter, the postMessage protocol and the checkout behave exactly as on a web page.
import 'dart:convert';
import 'dart:ui' show Color;

import 'embed_script.g.dart';
import 'models.dart';

/// The JavaScript channel the host page posts to.
const String bridgeChannel = 'SeatMap3DFlutter';

/// The object the host page puts on `window` for commands from the app.
const String hostObject = 'SeatMap3DHost';

/// `source` of every message the host page sends to the app.
const String bridgeSource = 'seatmap3d-bridge';
const int bridgeVersion = 1;

/// What the host page passes to render(). A null value gets the widget's default.
class HostPageOptions {
  const HostPageOptions({
    required this.publicKey,
    this.event,
    this.externalEvent,
    this.mode = SeatMap3DMode.book,
    this.venue,
    this.layout,
    this.lang,
    this.theme,
    this.accent,
    this.maxSeats,
    this.widgetUrl,
    this.title,
  });

  final String publicKey;
  final String? event;
  final String? externalEvent;

  /// [SeatMap3DMode.book], render()'s default, is left out of the config.
  final SeatMap3DMode mode;

  /// View mode without an event: a venue from the SeatMap3D library (`ven_...`).
  final String? venue;

  /// One of the venue's layouts (`lay_...`); null for its first layout.
  final String? layout;

  /// Null uses the language set for the site in the SeatMap3D dashboard.
  final SeatMap3DLang? lang;
  final SeatMap3DTheme? theme;

  /// Null uses the colour set for the site in the SeatMap3D dashboard.
  final Color? accent;
  final int? maxSeats;
  final String? widgetUrl;
  final String? title;
}

/// [color] as the widget takes it: `#rrggbb`, lower case. Alpha is dropped: the widget's
/// colours are opaque.
String accentHex(Color color) => '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

const _localHosts = {'localhost', '127.0.0.1', '::1'};

String _originOf(Uri uri) {
  final host = uri.host.contains(':') ? '[${uri.host}]' : uri.host;
  final defaultPort = (uri.scheme == 'https' && uri.port == 443) || (uri.scheme == 'http' && uri.port == 80);
  return '${uri.scheme}://$host${uri.hasPort && !defaultPort ? ':${uri.port}' : ''}';
}

/// The origin the host page runs at, normalized (`https://tickets.example.com`), or null when
/// [origin] isn't one: it must be `https://host[:port]` with no path, or `http://localhost:<port>`
/// (also 127.0.0.1 and [::1]) for testing with a `pk_test_` key.
String? normalizeOrigin(String origin) {
  final uri = Uri.tryParse(origin.trim());
  if (uri == null || uri.host.isEmpty || uri.userInfo.isNotEmpty) return null;
  if (uri.hasQuery || uri.hasFragment || (uri.path != '' && uri.path != '/')) return null;
  if (uri.scheme == 'https') return _originOf(uri);
  if (uri.scheme == 'http' && _localHosts.contains(uri.host)) return _originOf(uri);
  return null;
}

/// The base URL to load the host page with: the origin with a trailing slash.
String baseUrlFor(String origin) => '$origin/';

/// Whether the WebView may load [url] in its main frame. Only the host page itself (its base URL
/// or about:blank) and the widget's own origin are allowed; anything else, such as a link the
/// buyer taps, belongs in the system browser.
bool isAllowedNavigation(String url, String origin, String widgetUrl) {
  if (url == 'about:blank' || url == 'about:srcdoc') return true;
  final uri = Uri.tryParse(url);
  if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https') || uri.host.isEmpty) return false;
  if (_originOf(uri) == origin && (uri.path == '' || uri.path == '/') && !uri.hasQuery) return true;
  final widget = Uri.tryParse(widgetUrl);
  return widget != null && widget.host.isNotEmpty && _originOf(uri) == _originOf(widget);
}

/// JSON that is safe inside an inline `<script>`: no `</script>`, no `<!--`, no U+2028/2029.
String scriptJson(Object? value) => jsonEncode(value)
    .replaceAll('<', r'\u003c')
    .replaceAll(String.fromCharCode(0x2028), r'\u2028')
    .replaceAll(String.fromCharCode(0x2029), r'\u2029');

/// Keeps a script's text from closing its `<script>` element early.
String inlineScript(String js) => js
    .replaceAllMapped(RegExp('</(script)', caseSensitive: false), (m) => '<\\/${m[1]}')
    .replaceAll('<!--', r'<\x21--');

/// The render() options: only the values that are set, so render() applies its defaults.
Map<String, Object> renderConfig(HostPageOptions options) {
  final maxSeats = options.maxSeats;
  return {
    'publicKey': options.publicKey,
    if (options.event case final event? when event.isNotEmpty) 'event': event,
    if (options.externalEvent case final external? when external.isNotEmpty) 'externalEvent': external,
    if (options.mode == SeatMap3DMode.view) 'mode': options.mode.code,
    if (options.venue case final venue? when venue.isNotEmpty) 'venue': venue,
    if (options.layout case final layout? when layout.isNotEmpty) 'layout': layout,
    if (options.lang case final lang?) 'lang': lang.code,
    if (options.theme case final theme?) 'theme': theme.code,
    if (options.accent case final accent?) 'accent': accentHex(accent),
    if (maxSeats != null && maxSeats > 0) 'maxSeats': maxSeats,
    if (options.widgetUrl case final url? when url.isNotEmpty) 'widgetUrl': url,
    if (options.title case final title? when title.isNotEmpty) 'title': title,
  };
}

/// The host page's HTML. Every widget callback is relayed to the app through the
/// [bridgeChannel] JavaScript channel as `{ source: 'seatmap3d-bridge', v: 1, type, payload }`;
/// `hostReady` says the page can take commands.
String buildHostHtml(HostPageOptions options, {String script = embedScript}) {
  final bridge = '''
(function () {
  var config = ${scriptJson(renderConfig(options))};
  function post(type, payload) {
    var message = JSON.stringify({ source: '$bridgeSource', v: $bridgeVersion, type: type, payload: payload === undefined ? null : payload });
    if (window.$bridgeChannel) window.$bridgeChannel.postMessage(message);
  }
  var handle = null;
  try {
    handle = window.SeatMap3D.render(Object.assign({}, config, {
      container: document.getElementById('seatmap3d'),
      height: '100%',
      onReady: function (p) { post('ready', p); },
      onSelectionChange: function (p) { post('selectionChanged', p); },
      onCheckout: function (p) { post('checkout', p); },
      onHoldExpired: function () { post('holdExpired', null); },
      onError: function (p) { post('error', p); },
      onSeatView: function (p) { post('seatView', p); }
    }));
  } catch (e) {
    post('error', { code: 'invalid_options', message: String((e && e.message) || e) });
  }
  window.$hostObject = {
    setLang: function (lang) { if (handle) handle.setLang(lang); },
    setTheme: function (theme) { if (handle) handle.setTheme(theme); },
    setAccent: function (accent) { if (handle) handle.setAccent(accent); },
    clearSelection: function () { if (handle) handle.clearSelection(); }
  };
  post('hostReady', null);
})();''';

  return '''
<!DOCTYPE html>
<html>
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, maximum-scale=1, user-scalable=no, viewport-fit=cover">
<style>
html, body { margin: 0; padding: 0; height: 100%; overflow: hidden; background: transparent; -webkit-tap-highlight-color: transparent; }
#seatmap3d { height: 100%; }
</style>
</head>
<body>
<div id="seatmap3d"></div>
<script>${inlineScript(script)}</script>
<script>${inlineScript(bridge)}</script>
</body>
</html>
''';
}
