import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seatmap3d/seatmap3d.dart';
import 'package:seatmap3d/src/bridge.dart';
import 'package:webview_flutter_platform_interface/webview_flutter_platform_interface.dart';

import 'fake_webview.dart';

const origin = 'https://tickets.example.com';

void main() {
  late FakeWebViewPlatform platform;
  setUp(() => WebViewPlatform.instance = platform = FakeWebViewPlatform());

  Widget app(Widget child) => Directionality(textDirection: TextDirection.ltr, child: Column(children: [child]));

  SeatMap3D map({
    String? externalEvent = 'show-1',
    SeatMap3DMode mode = SeatMap3DMode.book,
    String? venue,
    String? layout,
    String origin = origin,
    SeatMap3DLang? lang,
    SeatMap3DTheme? theme,
    Color? accent,
    SeatMap3DController? controller,
    ValueChanged<SeatMap3DSelection>? onSelectionChange,
    ValueChanged<SeatMap3DSelection>? onCheckout,
    ValueChanged<SeatMap3DReady>? onReady,
    VoidCallback? onHoldExpired,
    ValueChanged<SeatMap3DError>? onError,
    ValueChanged<SeatMap3DViewedSeat>? onSeatView,
    ValueChanged<Uri>? onExternalLink,
  }) =>
      SeatMap3D(
        publicKey: 'pk_test_1',
        externalEvent: externalEvent,
        mode: mode,
        venue: venue,
        layout: layout,
        origin: origin,
        lang: lang,
        theme: theme,
        accent: accent,
        widgetUrl: 'https://widget.test/',
        height: 500,
        controller: controller,
        onReady: onReady,
        onSelectionChange: onSelectionChange,
        onCheckout: onCheckout,
        onHoldExpired: onHoldExpired,
        onError: onError,
        onSeatView: onSeatView,
        onExternalLink: onExternalLink,
      );

  testWidgets('loads the host page with the registered origin as base URL', (tester) async {
    await tester.pumpWidget(app(map(lang: SeatMap3DLang.he)));
    final web = platform.last;
    expect(web.javaScriptMode, JavaScriptMode.unrestricted);
    expect(web.channels.keys, ['SeatMap3DFlutter']);
    expect(web.loads, hasLength(1));
    expect(web.loads.single.baseUrl, 'https://tickets.example.com/');
    expect(web.loads.single.html, contains('"externalEvent":"show-1"'));
    expect(web.loads.single.html, contains('"lang":"he"'));
    expect(tester.getSize(find.byType(SeatMap3D)).height, 500);
  });

  testWidgets('without lang, none is passed', (tester) async {
    await tester.pumpWidget(app(map()));
    expect(platform.last.loads.single.html, isNot(contains('"lang"')));
  });

  testWidgets('controller calls wait for the host page, then run', (tester) async {
    final controller = SeatMap3DController();
    await tester.pumpWidget(app(map(controller: controller)));
    final web = platform.last;
    await controller.setLang(SeatMap3DLang.en);
    await controller.clearSelection();
    expect(web.scripts, isEmpty);
    web.post('hostReady');
    expect(web.scripts, [setLangScript(SeatMap3DLang.en), clearSelectionScript()]);
    await controller.setTheme(SeatMap3DTheme.dark);
    expect(web.scripts.last, setThemeScript(SeatMap3DTheme.dark));
  });

  testWidgets('changing lang or theme switches in place without reloading', (tester) async {
    await tester.pumpWidget(app(map(lang: SeatMap3DLang.he)));
    final web = platform.last;
    web.post('hostReady');
    await tester.pumpWidget(app(map(lang: SeatMap3DLang.ar, theme: SeatMap3DTheme.light)));
    expect(web.loads, hasLength(1));
    expect(web.scripts, [setLangScript(SeatMap3DLang.ar), setThemeScript(SeatMap3DTheme.light)]);
    // Removing lang keeps the language the widget shows.
    await tester.pumpWidget(app(map(theme: SeatMap3DTheme.light)));
    expect(web.scripts, hasLength(2));
  });

  testWidgets('accent goes into the page as #rrggbb and switches in place', (tester) async {
    final controller = SeatMap3DController();
    await tester.pumpWidget(app(map(accent: const Color(0xFF0B5FFF), controller: controller)));
    final web = platform.last;
    expect(web.loads.single.html, contains('"accent":"#0b5fff"'));
    web.post('hostReady');
    await tester.pumpWidget(app(map(accent: const Color(0x80E11D48), controller: controller)));
    await tester.pumpWidget(app(map(accent: const Color(0xFFE11D48), controller: controller)));
    await tester.pumpWidget(app(map(controller: controller)));
    await controller.setAccent(const Color(0xFF14213D));
    expect(web.loads, hasLength(1));
    expect(web.scripts, [setAccentScript('#e11d48'), setAccentScript(null), setAccentScript('#14213d')]);
  });

  testWidgets('a new event reloads, and calls wait for the new page', (tester) async {
    final controller = SeatMap3DController();
    await tester.pumpWidget(app(map(controller: controller)));
    final web = platform.last;
    web.post('hostReady');
    await tester.pumpWidget(app(map(controller: controller, externalEvent: 'show-2')));
    expect(web.loads, hasLength(2));
    expect(web.loads.last.html, contains('"externalEvent":"show-2"'));
    await controller.clearSelection();
    expect(web.scripts, isEmpty);
    web.post('hostReady');
    expect(web.scripts, [clearSelectionScript()]);
  });

  testWidgets('view mode with a venue and no event loads the venue', (tester) async {
    final errors = <String>[];
    await tester.pumpWidget(app(map(
      externalEvent: null,
      mode: SeatMap3DMode.view,
      venue: 'ven_shoham_arts',
      onError: (e) => errors.add(e.code),
    )));
    await tester.pump();
    final html = platform.last.loads.single.html;
    expect(html, contains('"mode":"view"'));
    expect(html, contains('"venue":"ven_shoham_arts"'));
    expect(html, isNot(contains('"externalEvent"')));
    expect(html, isNot(contains('"layout"')));
    expect(errors, isEmpty);
  });

  testWidgets('changing mode, venue or layout reloads, and calls wait for the new page', (tester) async {
    final controller = SeatMap3DController();
    await tester.pumpWidget(app(map(controller: controller, externalEvent: null, mode: SeatMap3DMode.view, venue: 'ven_a')));
    final web = platform.last;
    web.post('hostReady');
    await tester.pumpWidget(app(map(controller: controller, externalEvent: null, mode: SeatMap3DMode.view, venue: 'ven_a', layout: 'lay_2')));
    expect(web.loads, hasLength(2));
    expect(web.loads.last.html, contains('"layout":"lay_2"'));
    await tester.pumpWidget(app(map(controller: controller, externalEvent: null, mode: SeatMap3DMode.view, venue: 'ven_b', layout: 'lay_2')));
    expect(web.loads, hasLength(3));
    expect(web.loads.last.html, contains('"venue":"ven_b"'));
    await tester.pumpWidget(app(map(controller: controller, mode: SeatMap3DMode.view)));
    expect(web.loads, hasLength(4));
    expect(web.loads.last.html, contains('"externalEvent":"show-1"'));
    await tester.pumpWidget(app(map(controller: controller)));
    expect(web.loads, hasLength(5));
    expect(web.loads.last.html, isNot(contains('"mode"')));
    await controller.clearSelection();
    expect(web.scripts, isEmpty);
    web.post('hostReady');
    expect(web.scripts, [clearSelectionScript()]);
  });

  testWidgets('a view-only venue reports ready, typed', (tester) async {
    final seen = <SeatMap3DReady>[];
    await tester.pumpWidget(app(map(externalEvent: null, mode: SeatMap3DMode.view, venue: 'ven_shoham_arts', onReady: seen.add)));
    platform.last.post('ready', {
      'eventId': '',
      'eventName': '',
      'venueName': 'Shoham Arts',
      'lang': 'he',
      'mode': 'view',
      'venueId': 'ven_shoham_arts',
      'layoutId': 'lay_main',
    });
    expect(seen.single.mode, SeatMap3DMode.view);
    expect(seen.single.eventId, '');
    expect(seen.single.venueId, 'ven_shoham_arts');
    expect(seen.single.layoutId, 'lay_main');
  });

  testWidgets('a viewed seat reaches onSeatView, typed', (tester) async {
    final seen = <SeatMap3DViewedSeat>[];
    await tester.pumpWidget(app(map(externalEvent: null, mode: SeatMap3DMode.view, venue: 'ven_shoham_arts', onSeatView: seen.add)));
    platform.last
      ..post('seatView', {
        'id': 'hall-3-א',
        'section': 'hall',
        'sectionLabel': 'Hall',
        'row': 3,
        'number': 1,
        'rowLabel': 'ג',
        'seatLabel': 'א',
      })
      ..post('seatView', {'row': 1});
    expect(seen.single.sectionLabel, 'Hall');
    expect(seen.single.rowLabel, 'ג');
    expect(seen.single.seatLabel, 'א');
    expect(seen.single.row, 3);
  });

  testWidgets('widget events reach the callbacks, typed', (tester) async {
    final seen = <String>[];
    await tester.pumpWidget(app(map(
      onReady: (r) => seen.add('ready ${r.eventId} ${r.lang}'),
      onSelectionChange: (s) => seen.add('selection ${s.seats.length} ${s.total} ${s.currency}'),
      onCheckout: (s) => seen.add('checkout ${s.holdId}'),
      onHoldExpired: () => seen.add('expired'),
      onError: (e) => seen.add('error ${e.code}'),
    )));
    final web = platform.last;
    final selection = {
      'holdId': 'hld_1',
      'seats': [
        {'id': 'B3-12-7', 'section': 'B3', 'row': 12, 'number': 7, 'price': 24900},
      ],
      'total': 24900,
      'currency': 'ILS',
      'expiresAt': '2027-07-14T18:10:00Z',
    };
    web
      ..post('ready', {'eventId': 'evt_1', 'eventName': 'Show', 'venueName': 'Hall', 'lang': 'ar'})
      ..post('selectionChanged', selection)
      ..post('checkout', selection)
      ..post('holdExpired')
      ..post('error', {'code': 'hold_failed', 'message': 'x'})
      ..post('unknown', {});
    expect(seen, [
      'ready evt_1 SeatMap3DLang.ar',
      'selection 1 24900 ILS',
      'checkout hld_1',
      'expired',
      'error hold_failed',
    ]);
  });

  testWidgets('links leave the seat map; the widget iframe loads in place', (tester) async {
    final links = <Uri>[];
    await tester.pumpWidget(app(map(onExternalLink: links.add)));
    final nav = platform.last.navigation!;
    expect(await nav.request('https://tickets.example.com/'), NavigationDecision.navigate);
    expect(await nav.request('https://widget.test/?pk=pk_test_1', isMainFrame: false), NavigationDecision.navigate);
    expect(await nav.request('https://www.openstreetmap.org/copyright'), NavigationDecision.prevent);
    expect(await nav.request('intent://evil'), NavigationDecision.prevent);
    expect(links, [Uri.parse('https://www.openstreetmap.org/copyright')]);
  });

  testWidgets('a dead web content process reloads the page', (tester) async {
    await tester.pumpWidget(app(map()));
    final web = platform.last;
    web.navigation!.onWebResourceError!(const WebResourceError(
      errorCode: 1,
      description: 'terminated',
      errorType: WebResourceErrorType.webContentProcessTerminated,
    ));
    expect(web.loads, hasLength(2));
    web.navigation!.onWebResourceError!(const WebResourceError(errorCode: -1009, description: 'offline'));
    expect(web.loads, hasLength(2));
  });

  testWidgets('an origin that is not https (or localhost) is reported and nothing loads', (tester) async {
    final errors = <String>[];
    await tester.pumpWidget(app(map(origin: 'http://tickets.example.com', onError: (e) => errors.add(e.code))));
    await tester.pump();
    expect(platform.last.loads, isEmpty);
    expect(errors, ['invalid_options']);
  });

  testWidgets('without a height it fills a bounded parent, or is 640', (tester) async {
    const unsized = SeatMap3D(publicKey: 'pk', externalEvent: 'x', origin: origin);
    await tester.pumpWidget(const Directionality(
      textDirection: TextDirection.ltr,
      child: Center(child: SizedBox(height: 300, child: unsized)),
    ));
    expect(tester.getSize(find.byType(SeatMap3D)).height, 300);
    await tester.pumpWidget(const Directionality(
      textDirection: TextDirection.ltr,
      child: SingleChildScrollView(child: unsized),
    ));
    expect(tester.getSize(find.byType(SeatMap3D)).height, 640);
  });
}
