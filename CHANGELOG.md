## 0.3.0

First release on pub.dev, with the same features as the iOS and Android SDKs 0.3.0.

- The `SeatMap3D` widget, `SeatMap3DController`, and typed models for the widget's events.
- View-only mode: `mode` (`SeatMap3DMode.book`, the default, or `SeatMap3DMode.view`) on `SeatMap3D`. In view mode the widget only shows the hall and the view from any seat, with no prices, availability, holds or checkout; the selection, checkout and hold-expired callbacks never run and `maxSeats` is ignored. `venue` (`ven_...`) and `layout` (`lay_...`) show a venue from the SeatMap3D library without an event (view mode only; in book mode a venue alone is reported as `invalid_options`). Changing `mode`, `venue` or `layout` reloads the widget.
- `SeatMap3DReady` has `mode`, `venueId` and `layoutId`. `eventId` and `eventName` are empty when a venue is shown without an event.
- View mode: `onSeatView` on `SeatMap3D` gets a `SeatMap3DViewedSeat` (`id`, `section`, `sectionLabel`, `row`, `number`, `rowLabel`, `seatLabel`) each time a visitor opens the view from a seat. It never runs in book mode.
- `accent` (`Color?`) on `SeatMap3D` and `SeatMap3DController.setAccent`: the widget's brand colour, sent as `#rrggbb`. Null uses the colour set for the site in the dashboard.
