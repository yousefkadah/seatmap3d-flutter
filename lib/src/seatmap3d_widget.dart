import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'bridge.dart';
import 'embed_script.g.dart';
import 'host_page.dart';
import 'models.dart';

part 'controller.dart';

/// The SeatMap3D seat picker in a WebView.
///
/// The widget runs as a page of [origin], one of the origins registered for your site, so the
/// SeatMap3D API accepts your publishable key exactly as on your website. When the buyer presses
/// "Continue", [onCheckout] gets the selection: send its `holdId` to your server, which verifies
/// and books the hold with your secret key.
///
/// With [mode] [SeatMap3DMode.view] it only shows the hall, with no booking: visitors look around
/// and see the view from any seat. Give [event] or [externalEvent] for an event's hall, or [venue]
/// for a venue from the SeatMap3D library.
///
/// - Changing [publicKey], [event], [externalEvent], [mode], [venue], [layout], [origin],
///   [widgetUrl], [maxSeats] or [title] reloads the widget.
/// - Changing [lang], [theme] or [accent] switches in place; setting [accent] back to null goes
///   back to the dashboard colour.
class SeatMap3D extends StatefulWidget {
  const SeatMap3D({
    super.key,
    required this.publicKey,
    this.event,
    this.externalEvent,
    this.mode = SeatMap3DMode.book,
    this.venue,
    this.layout,
    required this.origin,
    this.lang,
    this.theme,
    this.accent,
    this.maxSeats,
    this.height,
    this.widgetUrl,
    this.title,
    this.controller,
    this.onReady,
    this.onSelectionChange,
    this.onCheckout,
    this.onHoldExpired,
    this.onError,
    this.onSeatView,
    this.onExternalLink,
  });

  /// Publishable key (`pk_live_...` or `pk_test_...`).
  final String publicKey;

  /// SeatMap3D event id. Give this or [externalEvent] (or, in view mode, [venue]).
  final String? event;

  /// Your own id for the event (the `external_id` you set when creating it).
  final String? externalEvent;

  /// [SeatMap3DMode.book] (the default) sells seats. [SeatMap3DMode.view] only shows the hall:
  /// visitors look around and see the view from any seat, with no prices, availability, holds or
  /// checkout. In view mode [onSelectionChange], [onCheckout] and [onHoldExpired] never run, and
  /// [maxSeats] is ignored.
  final SeatMap3DMode mode;

  /// View mode without an event: a venue from the SeatMap3D library (`ven_...`, listed on the
  /// dashboard's Venues page). Ignored when [event] or [externalEvent] is given. In book mode a
  /// venue alone is refused with an `invalid_options` error.
  final String? venue;

  /// One of the venue's layouts (`lay_...`). Null shows the venue's first layout.
  final String? layout;

  /// One of the origins registered for your site in the SeatMap3D dashboard, such as
  /// `https://tickets.example.com`. The app never loads anything from it: the widget only runs as
  /// a page of that origin. With a `pk_test_` key, `http://localhost:<port>` works too.
  final String origin;

  /// Null uses the language set for your site in the SeatMap3D dashboard.
  final SeatMap3DLang? lang;

  /// Null uses the widget's default, [SeatMap3DTheme.auto], which follows the buyer's device.
  final SeatMap3DTheme? theme;

  /// Your brand colour for the widget's buttons, links and highlights, in light and dark. It is
  /// sent as `#rrggbb` (alpha is dropped). Null uses the colour set for your site in the
  /// SeatMap3D dashboard, SeatMap3D gold by default.
  final Color? accent;

  /// Upper limit on seats per order, below the event's own limit.
  final int? maxSeats;

  /// Height in logical pixels. Null fills a parent of bounded height, or is 640.
  final double? height;

  /// Override the hosted widget's URL (staging, local development).
  final String? widgetUrl;

  /// Accessible name of the widget.
  final String? title;

  /// Switches language, theme or brand colour, or clears the selection, from your code.
  final SeatMap3DController? controller;

  final ValueChanged<SeatMap3DReady>? onReady;

  /// The selection changed (seats added or removed, or the hold renewed).
  final ValueChanged<SeatMap3DSelection>? onSelectionChange;

  /// The buyer pressed "Continue". Send `selection.holdId` to your server.
  final ValueChanged<SeatMap3DSelection>? onCheckout;

  /// The hold ran out and the seats were released.
  final VoidCallback? onHoldExpired;
  final ValueChanged<SeatMap3DError>? onError;

  /// View mode: a visitor opened the view from a seat (from the list, the row strip or the 3D
  /// map). `rowLabel` and `seatLabel` are as the venue's chart prints them. Never runs in book mode.
  final ValueChanged<SeatMap3DViewedSeat>? onSeatView;

  /// The buyer tapped a link in the widget. The WebView stays on the seat map; open the link in
  /// the browser here (for example with `url_launcher`) if you like.
  final ValueChanged<Uri>? onExternalLink;

  @override
  State<SeatMap3D> createState() => _SeatMap3DState();
}

class _SeatMap3DState extends State<SeatMap3D> {
  /// The 3D view takes every gesture that starts on it, even inside a scroll view.
  static final _gestures = <Factory<OneSequenceGestureRecognizer>>{
    const Factory<OneSequenceGestureRecognizer>(EagerGestureRecognizer.new),
  };

  late final WebViewController _web;
  final _ownController = SeatMap3DController();
  SeatMap3DController get _controller => widget.controller ?? _ownController;

  /// The normalized origin of the loaded page, or null if [SeatMap3D.origin] is invalid.
  String? _pageOrigin;
  bool _hostReady = false;

  @override
  void initState() {
    super.initState();
    _web = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..addJavaScriptChannel(bridgeChannel, onMessageReceived: (message) => _onMessage(message.message))
      ..setNavigationDelegate(NavigationDelegate(
        onNavigationRequest: _onNavigationRequest,
        onWebResourceError: _onWebResourceError,
      ));
    // Transparent, so the page's corners show the app behind them (not supported on macOS).
    if (defaultTargetPlatform != TargetPlatform.macOS) _web.setBackgroundColor(const Color(0x00000000));
    _load();
  }

  @override
  void didUpdateWidget(SeatMap3D old) {
    super.didUpdateWidget(old);
    final oldController = old.controller ?? _ownController;
    if (oldController != _controller) {
      _controller._takeOver(oldController);
      if (_hostReady) _controller._attach(_web.runJavaScript);
    }
    if (widget.publicKey != old.publicKey ||
        widget.event != old.event ||
        widget.externalEvent != old.externalEvent ||
        widget.mode != old.mode ||
        widget.venue != old.venue ||
        widget.layout != old.layout ||
        widget.origin != old.origin ||
        widget.widgetUrl != old.widgetUrl ||
        widget.maxSeats != old.maxSeats ||
        widget.title != old.title) {
      _load();
      return;
    }
    final lang = widget.lang;
    if (lang != null && lang != _controller._shownLang) _controller.setLang(lang).ignore();
    final theme = widget.theme;
    if (theme != null && theme != _controller._shownTheme) _controller.setTheme(theme).ignore();
    final accent = widget.accent;
    if ((accent == null ? null : accentHex(accent)) != _controller._shownAccent) {
      _controller.setAccent(accent).ignore();
    }
  }

  @override
  void dispose() {
    _controller._reset();
    super.dispose();
  }

  void _load() {
    _hostReady = false;
    // A new page starts with the current lang, theme and colour; commands for the old one are moot.
    final accent = widget.accent;
    _controller._reset(lang: widget.lang, theme: widget.theme, accent: accent == null ? null : accentHex(accent));
    final origin = _pageOrigin = normalizeOrigin(widget.origin);
    if (origin == null) {
      final error = SeatMap3DError(
        code: 'invalid_options',
        message: 'SeatMap3D: origin must be https://host[:port] (registered for your site) '
            'or http://localhost:<port>; got "${widget.origin}"',
      );
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (widget.onError != null) {
          widget.onError!(error);
        } else {
          debugPrint(error.message);
        }
      });
      return;
    }
    final html = buildHostHtml(HostPageOptions(
      publicKey: widget.publicKey,
      event: widget.event,
      externalEvent: widget.externalEvent,
      mode: widget.mode,
      venue: widget.venue,
      layout: widget.layout,
      lang: widget.lang,
      theme: widget.theme,
      accent: widget.accent,
      maxSeats: widget.maxSeats,
      widgetUrl: widget.widgetUrl,
      title: widget.title,
    ));
    _web.loadHtmlString(html, baseUrl: baseUrlFor(origin));
  }

  void _onMessage(String raw) {
    if (!mounted) return;
    switch (parseBridgeMessage(raw)) {
      case null:
        return;
      case HostReadyMessage():
        _hostReady = true;
        _controller._attach(_web.runJavaScript);
      case ReadyMessage(:final ready):
        _controller._shownLang = ready.lang ?? _controller._shownLang;
        widget.onReady?.call(ready);
      case SelectionChangedMessage(:final selection):
        widget.onSelectionChange?.call(selection);
      case CheckoutMessage(:final selection):
        widget.onCheckout?.call(selection);
      case HoldExpiredMessage():
        widget.onHoldExpired?.call();
      case ErrorMessage(:final error):
        widget.onError?.call(error);
      case SeatViewMessage(:final seat):
        widget.onSeatView?.call(seat);
    }
  }

  NavigationDecision _onNavigationRequest(NavigationRequest request) {
    final origin = _pageOrigin;
    // Frames inside the page (the widget iframe) load freely; the page itself stays put.
    if (!request.isMainFrame ||
        origin == null ||
        isAllowedNavigation(request.url, origin, widget.widgetUrl ?? defaultWidgetUrl)) {
      return NavigationDecision.navigate;
    }
    final uri = Uri.tryParse(request.url);
    if (uri != null && (uri.isScheme('http') || uri.isScheme('https'))) widget.onExternalLink?.call(uri);
    return NavigationDecision.prevent;
  }

  void _onWebResourceError(WebResourceError error) {
    // iOS ended the web content process (memory pressure): load the page again.
    if (error.errorType == WebResourceErrorType.webContentProcessTerminated && mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    Widget view = _pageOrigin == null
        ? const SizedBox.expand()
        : WebViewWidget(controller: _web, gestureRecognizers: _gestures);
    if (widget.title != null) view = Semantics(label: widget.title, container: true, child: view);
    final height = widget.height;
    if (height != null) return SizedBox(height: height, child: view);
    return LayoutBuilder(
      builder: (context, constraints) =>
          SizedBox(height: constraints.hasBoundedHeight ? constraints.maxHeight : 640, child: view),
    );
  }
}
