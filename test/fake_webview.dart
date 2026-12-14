// A stand-in for the platform WebView, so widget tests can see what SeatMap3D loads and runs,
// and post messages to it as the host page would.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:webview_flutter_platform_interface/webview_flutter_platform_interface.dart';

class FakeWebViewPlatform extends WebViewPlatform {
  final controllers = <FakeWebViewController>[];

  FakeWebViewController get last => controllers.last;

  @override
  PlatformWebViewController createPlatformWebViewController(PlatformWebViewControllerCreationParams params) {
    final controller = FakeWebViewController(params);
    controllers.add(controller);
    return controller;
  }

  @override
  PlatformNavigationDelegate createPlatformNavigationDelegate(PlatformNavigationDelegateCreationParams params) =>
      FakeNavigationDelegate(params);

  @override
  PlatformWebViewWidget createPlatformWebViewWidget(PlatformWebViewWidgetCreationParams params) =>
      FakeWebViewWidget(params);
}

class FakeWebViewController extends PlatformWebViewController {
  FakeWebViewController(super.params) : super.implementation();

  final loads = <({String html, String? baseUrl})>[];
  final scripts = <String>[];
  final channels = <String, void Function(JavaScriptMessage)>{};
  JavaScriptMode? javaScriptMode;
  FakeNavigationDelegate? navigation;
  Color? background;

  @override
  Future<void> setJavaScriptMode(JavaScriptMode javaScriptMode) async => this.javaScriptMode = javaScriptMode;

  @override
  Future<void> addJavaScriptChannel(JavaScriptChannelParams params) async =>
      channels[params.name] = params.onMessageReceived;

  @override
  Future<void> setPlatformNavigationDelegate(PlatformNavigationDelegate handler) async =>
      navigation = handler as FakeNavigationDelegate;

  @override
  Future<void> setBackgroundColor(Color color) async => background = color;

  @override
  Future<void> loadHtmlString(String html, {String? baseUrl}) async => loads.add((html: html, baseUrl: baseUrl));

  @override
  Future<void> runJavaScript(String javaScript) async => scripts.add(javaScript);

  /// Posts a message through the bridge channel, as the host page does.
  void post(String type, [Object? payload]) => channels['SeatMap3DFlutter']!(
        JavaScriptMessage(message: jsonEncode({'source': 'seatmap3d-bridge', 'v': 1, 'type': type, 'payload': payload})),
      );
}

class FakeNavigationDelegate extends PlatformNavigationDelegate {
  FakeNavigationDelegate(super.params) : super.implementation();

  NavigationRequestCallback? onNavigationRequest;
  WebResourceErrorCallback? onWebResourceError;

  @override
  Future<void> setOnNavigationRequest(NavigationRequestCallback onNavigationRequest) async =>
      this.onNavigationRequest = onNavigationRequest;

  @override
  Future<void> setOnWebResourceError(WebResourceErrorCallback onWebResourceError) async =>
      this.onWebResourceError = onWebResourceError;

  FutureOr<NavigationDecision> request(String url, {bool isMainFrame = true}) =>
      onNavigationRequest!(NavigationRequest(url: url, isMainFrame: isMainFrame));
}

class FakeWebViewWidget extends PlatformWebViewWidget {
  FakeWebViewWidget(super.params) : super.implementation();

  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}
