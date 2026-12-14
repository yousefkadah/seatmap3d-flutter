import 'dart:ui' show Color;

import 'package:flutter_test/flutter_test.dart';
import 'package:seatmap3d/seatmap3d.dart';
import 'package:seatmap3d/src/embed_script.g.dart';
import 'package:seatmap3d/src/host_page.dart';

const widget = 'https://widget.test/';
const options = HostPageOptions(publicKey: 'pk_test_1', externalEvent: 'show-1', widgetUrl: widget);

List<String> scriptsOf(String html) =>
    RegExp(r'<script>([\s\S]*?)</script>').allMatches(html).map((m) => m[1]!).toList();

void main() {
  test('the generated embed script is the IIFE build and names its default widget URL', () {
    expect(embedScript, startsWith('var SeatMap3D='));
    expect(defaultWidgetUrl, startsWith('https://'));
  });

  test('the page has the embed script, then the bridge to the Flutter channel', () {
    final html = buildHostHtml(options);
    expect(html, startsWith('<!DOCTYPE html>'));
    final scripts = scriptsOf(html);
    expect(scripts, hasLength(2));
    expect(scripts[0], embedScript);
    expect(scripts[1], contains('window.SeatMap3DFlutter.postMessage(message)'));
    expect(scripts[1], contains('window.SeatMap3D.render('));
    expect(scripts[1], contains("height: '100%'"));
    expect(scripts[1], contains('window.SeatMap3DHost = {'));
    expect(scripts[1], contains("post('hostReady', null)"));
    for (final callback in ['onReady', 'onSelectionChange', 'onCheckout', 'onHoldExpired', 'onError', 'onSeatView']) {
      expect(scripts[1], contains('$callback: function'));
    }
  });

  test('render() gets only the values that were set', () {
    expect(renderConfig(options), {'publicKey': 'pk_test_1', 'externalEvent': 'show-1', 'widgetUrl': widget});
    expect(
      renderConfig(const HostPageOptions(
        publicKey: 'pk_live_1',
        event: 'evt_1',
        lang: SeatMap3DLang.ar,
        theme: SeatMap3DTheme.dark,
        accent: Color(0xFF0B5FFF),
        maxSeats: 4,
        title: 'Seats',
      )),
      {'publicKey': 'pk_live_1', 'event': 'evt_1', 'lang': 'ar', 'theme': 'dark', 'accent': '#0b5fff', 'maxSeats': 4, 'title': 'Seats'},
    );
    expect(renderConfig(const HostPageOptions(publicKey: 'pk', event: '', maxSeats: 0)), {'publicKey': 'pk'});
  });

  test('mode, venue and layout go to render() only when set; book is render()\'s default', () {
    expect(renderConfig(const HostPageOptions(publicKey: 'pk', externalEvent: 'x', mode: SeatMap3DMode.book, venue: '', layout: '')),
        {'publicKey': 'pk', 'externalEvent': 'x'});
    expect(renderConfig(const HostPageOptions(publicKey: 'pk', externalEvent: 'x', mode: SeatMap3DMode.view)),
        {'publicKey': 'pk', 'externalEvent': 'x', 'mode': 'view'});
    expect(
      renderConfig(const HostPageOptions(
        publicKey: 'pk',
        mode: SeatMap3DMode.view,
        venue: 'ven_shoham_arts',
        layout: 'lay_main',
        maxSeats: 4,
      )),
      {'publicKey': 'pk', 'mode': 'view', 'venue': 'ven_shoham_arts', 'layout': 'lay_main', 'maxSeats': 4},
    );
    final bridge = scriptsOf(buildHostHtml(options))[1];
    expect(bridge, isNot(contains('"mode"')));
    expect(bridge, isNot(contains('"venue"')));
    expect(bridge, isNot(contains('"layout"')));
  });

  test('the embed script accepts a venue in view mode and refuses it in book mode', () {
    // render() makes the checks; the host page reports what it throws as `invalid_options`.
    expect(embedScript, contains('SeatMap3D: give event, externalEvent or venue'));
    expect(embedScript, contains("a venue alone can only be shown in view mode (mode: 'view')"));
    expect(scriptsOf(buildHostHtml(options))[1], contains("post('error', { code: 'invalid_options'"));
  });

  test('the two modes and their codes', () {
    expect(SeatMap3DMode.values.map((m) => m.code), ['book', 'view']);
    expect(SeatMap3DMode.fromCode('view'), SeatMap3DMode.view);
    expect(SeatMap3DMode.fromCode('book'), SeatMap3DMode.book);
    expect(SeatMap3DMode.fromCode(null), SeatMap3DMode.book);
    expect(SeatMap3DMode.fromCode('other'), SeatMap3DMode.book);
  });

  test('accent is sent as lower-case #rrggbb, without alpha', () {
    expect(accentHex(const Color(0xFF0B5FFF)), '#0b5fff');
    expect(accentHex(const Color(0x00FCA311)), '#fca311');
    expect(accentHex(const Color(0xFF000000)), '#000000');
    expect(scriptsOf(buildHostHtml(options))[1], isNot(contains('"accent"')));
    expect(scriptsOf(buildHostHtml(options))[1], contains('setAccent: function (accent)'));
  });

  test('no lang is passed when none is given, so the dashboard language applies', () {
    expect(scriptsOf(buildHostHtml(options))[1], isNot(contains('"lang"')));
    const fr = HostPageOptions(publicKey: 'pk_test_1', externalEvent: 'show-1', lang: SeatMap3DLang.fr);
    expect(scriptsOf(buildHostHtml(fr))[1], contains('"lang":"fr"'));
  });

  test('values cannot close the script element', () {
    const title = '</script><script>alert(1)</script><!--';
    final html = buildHostHtml(const HostPageOptions(publicKey: 'pk', externalEvent: 'x', title: title));
    expect(scriptsOf(html), hasLength(2));
    expect(html, isNot(contains('<script>alert')));
    expect(html, contains(r'"title":"\u003c/script>\u003cscript>alert(1)\u003c/script>\u003c!--"'));
    expect(inlineScript('a("</SCRIPT>");b("<!--")'), r'a("<\/SCRIPT>");b("<\x21--")');
    expect(scriptJson({'a': '<b>${String.fromCharCode(0x2028)}'}), r'{"a":"\u003cb>\u2028"}');
  });

  test('normalizeOrigin accepts registered https origins and local test origins only', () {
    expect(normalizeOrigin('https://Tickets.Example.com/'), 'https://tickets.example.com');
    expect(normalizeOrigin('https://tickets.example.com:443'), 'https://tickets.example.com');
    expect(normalizeOrigin('https://tickets.example.com:8443'), 'https://tickets.example.com:8443');
    expect(normalizeOrigin('http://localhost:5173'), 'http://localhost:5173');
    expect(normalizeOrigin('http://127.0.0.1:8080/'), 'http://127.0.0.1:8080');
    expect(normalizeOrigin('http://[::1]:3000'), 'http://[::1]:3000');
    for (final bad in [
      'http://tickets.example.com',
      'https://tickets.example.com/shows',
      'tickets.example.com',
      'https://',
      'https://a.com?x=1',
      'https://a.com#x',
      'https://u:p@a.com',
      'file:///index.html',
      '',
    ]) {
      expect(normalizeOrigin(bad), isNull, reason: bad);
    }
    expect(baseUrlFor('https://tickets.example.com'), 'https://tickets.example.com/');
  });

  test('only the host page and the widget origin may load in the main frame', () {
    const origin = 'https://tickets.example.com';
    expect(isAllowedNavigation('https://tickets.example.com/', origin, widget), isTrue);
    expect(isAllowedNavigation('https://tickets.example.com', origin, widget), isTrue);
    expect(isAllowedNavigation('about:blank', origin, widget), isTrue);
    expect(isAllowedNavigation('https://widget.test/?pk=pk_test_1&embed=1', origin, widget), isTrue);
    expect(isAllowedNavigation('https://tickets.example.com/other', origin, widget), isFalse);
    expect(isAllowedNavigation('https://www.openstreetmap.org/copyright', origin, widget), isFalse);
    expect(isAllowedNavigation('javascript:alert(1)', origin, widget), isFalse);
  });

  test('six languages, two of them right to left', () {
    expect(SeatMap3DLang.values.map((l) => l.code), ['he', 'en', 'ar', 'ru', 'fr', 'hi']);
    expect(SeatMap3DLang.values.where((l) => l.isRtl), [SeatMap3DLang.he, SeatMap3DLang.ar]);
    expect(SeatMap3DLang.fromCode('hi'), SeatMap3DLang.hi);
    expect(SeatMap3DLang.fromCode('xx'), isNull);
    expect(SeatMap3DTheme.values.map((t) => t.code), ['auto', 'light', 'dark']);
  });
}
