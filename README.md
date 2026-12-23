> **This package is now Seat3DMap.** Use [seat3dmap-flutter](https://github.com/yousefkadah/seat3dmap-flutter). Install `seat3dmap` from [pub.dev](https://pub.dev/packages/seat3dmap).
> This repository is no longer updated, and its versions don't work with today's widget.

# seatmap3d

The SeatMap3D 3D "view from your seat" picker for Flutter apps on iOS and Android, through `webview_flutter`.

```yaml
dependencies:
  seatmap3d: ^0.3.0
```

## How it works

The publishable key only works from the origins you registered for your site, and the widget talks to the page that embeds it with `postMessage`. So `SeatMap3D` loads a small host page with `loadHtmlString(html, baseUrl: origin)`. The page runs as a page of your registered origin (`https://tickets.example.com`) and calls the same `render()` your website uses. The app never requests anything from that origin; it only uses it as the page's identity.

The embed script is built into the package, so nothing loads from a CDN. The widget itself loads from the hosted widget URL (or `widgetUrl`).

## Example

```dart
import 'package:seatmap3d/seatmap3d.dart';

SeatMap3D(
  publicKey: 'pk_live_...',
  externalEvent: show.id,
  origin: 'https://tickets.example.com',
  onCheckout: (selection) => startCheckout(selection.holdId!),
)
```

Send only the hold id to your own backend:

```dart
Future<void> startCheckout(String holdId) async {
  final response = await http.post(
    Uri.parse('https://api.tickets.example.com/checkout'),
    headers: {'Content-Type': 'application/json'},
    body: jsonEncode({'holdId': holdId}),
  );
  // ...continue to your payment screen
}
```

Your server verifies the hold with the **secret key**, which never ships in the app:

```ts
// POST /checkout  { holdId }
import { SeatMap3D } from '@seatmap3d/node'
const seatmap = new SeatMap3D(process.env.SEATMAP3D_SECRET_KEY!)

const hold = await seatmap.holds.get(req.body.holdId)
if (hold.status !== 'active') return res.status(409).json({ error: 'seats_released' })
const order = await createOrder(hold) // hold.seats, hold.total in hold.currency's minor unit
// After payment: seatmap.holds.book(hold.id, { order_ref: order.id }, { idempotencyKey: `order-${order.id}` })
```

Never trust seats or prices sent by the app; read them from the hold. A full screen is in [`example/lib/main.dart`](example/lib/main.dart).

## Parameters

| Parameter | |
| --- | --- |
| `publicKey` | Required. `pk_live_...` or `pk_test_...`. |
| `event` / `externalEvent` | One of them is required: the SeatMap3D event id, or your own id for it. In view mode, `venue` works instead. |
| `mode` | `SeatMap3DMode.book` (the default) sells seats. `SeatMap3DMode.view` only shows the hall: see [View only](#view-only). |
| `venue` | View mode without an event: a venue from the SeatMap3D library (`ven_...`, listed on the dashboard's Venues page). Ignored when `event` or `externalEvent` is given. |
| `layout` | One of the venue's layouts (`lay_...`). Null shows the venue's first layout. |
| `origin` | Required. A registered origin of your site, `https://host[:port]`. With a `pk_test_` key, `http://localhost:<port>` also works. |
| `lang` | `SeatMap3DLang.he` `en` `ar` `ru` `fr` `hi`. Null uses the language set for your site in the dashboard. `lang.isRtl` is true for `he` and `ar`. |
| `theme` | `SeatMap3DTheme.auto` (the widget's default, follows the device), `light`, `dark`. |
| `accent` | Your brand colour (`Color?`), for buttons, links and highlights in light and dark. Sent as `#rrggbb`; alpha is dropped. Null uses the colour set for your site in the dashboard (SeatMap3D gold by default). |
| `maxSeats` | Upper limit on seats per order, below the event's own limit. |
| `height` | Logical pixels. Null fills a parent of bounded height (such as `Expanded`), or is 640. |
| `widgetUrl` | Override the hosted widget's URL (staging, local development). |
| `title` | Accessible name of the widget. |
| `controller` | A `SeatMap3DController`. |
| `onReady` | `SeatMap3DReady`: `eventId`, `eventName`, `venueName`, `lang`, `mode`, `venueId`, `layoutId`. `eventId` and `eventName` are empty when a venue is shown without an event. |
| `onSelectionChange` | `SeatMap3DSelection`: `holdId`, `seats`, `total`, `currency`, `expiresAt`, on every change. |
| `onCheckout` | The same, when the buyer presses *Continue*. Send `holdId` to your server. |
| `onHoldExpired` | The hold ran out and the seats were released. |
| `onError` | `SeatMap3DError`: `code`, `message`. An invalid `origin` or a missing key or event is `invalid_options`. |
| `onSeatView` | View mode only. `SeatMap3DViewedSeat`: `id`, `section`, `sectionLabel`, `row`, `number`, `rowLabel`, `seatLabel`, when a visitor opens the view from a seat. |
| `onExternalLink` | The buyer tapped a link in the widget (venue sources, map attribution). Open it with `url_launcher` if you like; the WebView stays on the seat map. |

Prices (`seat.price`, `total`) are integers in the minor unit of the event's `currency`: agorot for ILS, fils for AED. `expiresAt` is a `DateTime`.

- Changing `publicKey`, `event`, `externalEvent`, `mode`, `venue`, `layout`, `origin`, `widgetUrl`, `maxSeats` or `title` reloads the widget.
- Changing `lang`, `theme` or `accent` switches in place. Setting `lang` back to null keeps the current language; setting `accent` back to null goes back to the dashboard colour.
- The widget takes every gesture that starts on it, so it can rotate and zoom inside a scroll view.
- If iOS ends the WebView's web content process (memory pressure), the widget loads again.

## View only

To let visitors look around a hall in 3D and see the view from any seat, with no prices, no availability and no booking, set `mode: SeatMap3DMode.view`. Show an event's hall with `event` or `externalEvent`, or a venue from the library with `venue` (and `layout` for one of its layouts):

```dart
SeatMap3D(
  publicKey: 'pk_live_...',
  mode: SeatMap3DMode.view,
  venue: 'ven_shoham_arts',
  origin: 'https://tickets.example.com',
  onSeatView: (seat) => debugPrint('${seat.sectionLabel}, row ${seat.rowLabel}, seat ${seat.seatLabel}'),
)
```

In view mode the widget holds nothing: `onSelectionChange`, `onCheckout` and `onHoldExpired` never run, and `maxSeats` is ignored. `onSeatView` runs each time a visitor opens the view from a seat, from the list, the row strip or the 3D map; `rowLabel` and `seatLabel` are as the venue's chart prints them (`12` or `א`, `7` or `A1`). `onReady` and `onError` work as usual. In book mode a `venue` alone is refused with an `invalid_options` error.

## Controller

```dart
final seats = SeatMap3DController();

SeatMap3D(controller: seats, ...)

seats.setLang(SeatMap3DLang.en);
seats.setTheme(SeatMap3DTheme.dark);
seats.setAccent(const Color(0xFF0B5FFF)); // null: back to the dashboard colour
seats.clearSelection();
```

Calls made before the widget has loaded are delivered once it is ready.

## Platform setup

- **Android:** add `<uses-permission android:name="android.permission.INTERNET" />` to `android/app/src/main/AndroidManifest.xml`. Flutter's template has it only in the debug and profile manifests, so release builds would show nothing without it.
- **iOS:** nothing for `https` widgets. App Transport Security blocks plain `http`.
- **Local testing only:** to load a widget from `http://localhost` or `http://10.0.2.2`, add `NSAppTransportSecurity` → `NSAllowsLocalNetworking` to `ios/Runner/Info.plist`, and `<application android:usesCleartextTraffic="true"/>` to `android/app/src/debug/AndroidManifest.xml`. Keep both out of release builds. The example app does this.

## Local development

Run the widget locally (`npm run dev -w @seatmap3d/widget`) and point the example at it. The demo key `pk_test_demo` needs no backend:

```sh
cd example
flutter run   # pk_test_demo, origin http://localhost:8080, widget at localhost:5173 (10.0.2.2:5173 on Android)
flutter run --dart-define=SEATMAP3D_PUBLIC_KEY=pk_test_... --dart-define=SEATMAP3D_ORIGIN=https://tickets.example.com \
            --dart-define=SEATMAP3D_WIDGET_URL= --dart-define=CHECKOUT_URL=https://api.tickets.example.com/checkout
```

## Development

This package is developed in the SeatMap3D monorepo (`packages/flutter`), next to the embed script and the widget. [github.com/yousefkadah/seatmap3d-flutter](https://github.com/yousefkadah/seatmap3d-flutter) is the published copy of each version, and pub.dev gets the same version; both are made by `scripts/release-native-sdk.mjs` there. `tool/sync_embed.mjs` runs only in the monorepo; `flutter analyze` and `flutter test` work in the public repository too.

```sh
node tool/sync_embed.mjs   # inline packages/embed/dist/seatmap3d.js into lib/src/embed_script.g.dart
                           # (--build builds the embed first; --check fails if the file is out of date)
flutter analyze
flutter test               # host page HTML, message parsing, controller scripts, the widget on a fake WebView
```
