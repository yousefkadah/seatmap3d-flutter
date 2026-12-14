// Messages between the host page and the app. The page relays the embed's callbacks, so the
// payloads are the embed protocol's (packages/embed/src/protocol.ts); they are checked and
// normalized here because they cross the bridge as strings.
import 'dart:convert';

import 'host_page.dart';
import 'models.dart';

/// A message from the host page.
sealed class BridgeMessage {
  const BridgeMessage();
}

/// The host page ran its script and accepts commands.
final class HostReadyMessage extends BridgeMessage {
  const HostReadyMessage();
}

final class ReadyMessage extends BridgeMessage {
  const ReadyMessage(this.ready);
  final SeatMap3DReady ready;
}

final class SelectionChangedMessage extends BridgeMessage {
  const SelectionChangedMessage(this.selection);
  final SeatMap3DSelection selection;
}

final class CheckoutMessage extends BridgeMessage {
  const CheckoutMessage(this.selection);
  final SeatMap3DSelection selection;
}

final class HoldExpiredMessage extends BridgeMessage {
  const HoldExpiredMessage();
}

final class ErrorMessage extends BridgeMessage {
  const ErrorMessage(this.error);
  final SeatMap3DError error;
}

/// View mode: a visitor opened the view from a seat.
final class SeatViewMessage extends BridgeMessage {
  const SeatViewMessage(this.seat);
  final SeatMap3DViewedSeat seat;
}

/// Reads a message the host page posted, or returns null for anything else (malformed JSON,
/// another source, unknown types). Prices stay integers in the currency's minor unit.
BridgeMessage? parseBridgeMessage(String raw) {
  final Object? json;
  try {
    json = jsonDecode(raw);
  } on FormatException {
    return null;
  }
  if (json is! Map || json['source'] != bridgeSource || json['v'] != bridgeVersion) return null;
  final payload = json['payload'];
  return switch (json['type']) {
    'hostReady' => const HostReadyMessage(),
    'holdExpired' => const HoldExpiredMessage(),
    'ready' => switch (SeatMap3DReady.fromJson(payload)) { final ready? => ReadyMessage(ready), null => null },
    'selectionChanged' => switch (SeatMap3DSelection.fromJson(payload)) {
        final selection? => SelectionChangedMessage(selection),
        null => null,
      },
    'checkout' => switch (SeatMap3DSelection.fromJson(payload)) { final selection? => CheckoutMessage(selection), null => null },
    'error' => switch (SeatMap3DError.fromJson(payload)) { final error? => ErrorMessage(error), null => null },
    'seatView' => switch (SeatMap3DViewedSeat.fromJson(payload)) { final seat? => SeatViewMessage(seat), null => null },
    _ => null,
  };
}

/// The JavaScript that runs a command on the host page. It does nothing if the page isn't there.
String commandScript(String method, [String? argument]) =>
    'window.$hostObject&&window.$hostObject.$method(${argument == null ? '' : scriptJson(argument)});true;';

String setLangScript(SeatMap3DLang lang) => commandScript('setLang', lang.code);

String setThemeScript(SeatMap3DTheme theme) => commandScript('setTheme', theme.code);

/// A brand colour as `#rrggbb`, or null for the site's colour from the dashboard.
String setAccentScript(String? accent) =>
    accent == null ? 'window.$hostObject&&window.$hostObject.setAccent(null);true;' : commandScript('setAccent', accent);

String clearSelectionScript() => commandScript('clearSelection');
