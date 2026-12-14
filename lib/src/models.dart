import 'package:flutter/foundation.dart';

/// The widget's languages.
enum SeatMap3DLang {
  he,
  en,
  ar,
  ru,
  fr,
  hi;

  /// The code the widget uses, such as `he`.
  String get code => name;

  /// Whether the language is written right to left (Hebrew, Arabic).
  bool get isRtl => this == he || this == ar;

  /// The language for [code], or null if the widget reports one this version doesn't know.
  static SeatMap3DLang? fromCode(String? code) {
    for (final lang in values) {
      if (lang.code == code) return lang;
    }
    return null;
  }
}

/// The widget's color theme. [auto] follows the buyer's device and is the widget's default.
enum SeatMap3DTheme {
  auto,
  light,
  dark;

  String get code => name;
}

/// What the widget is for.
enum SeatMap3DMode {
  /// The default: buyers pick seats, the widget holds them and hands the hold to your checkout.
  book,

  /// Visitors look around the hall and see the view from any seat, with no prices, no
  /// availability and no booking. The widget holds nothing, so the selection, checkout and
  /// hold-expired callbacks never run.
  view;

  /// The code the widget uses: `book` or `view`.
  String get code => name;

  /// The mode for [code]; [book] for anything else, such as a widget that does not report one.
  static SeatMap3DMode fromCode(String? code) => code == view.code ? view : book;
}

String _string(Object? value, [String fallback = '']) => switch (value) {
      String s => s,
      num n => '$n',
      _ => fallback,
    };

int _int(Object? value) => value is num && value.isFinite ? value.round() : 0;

String? _stringOrNull(Object? value) => value is String && value.isNotEmpty ? value : null;

/// A seat in the buyer's selection.
@immutable
class SeatMap3DSeat {
  const SeatMap3DSeat({
    required this.id,
    required this.section,
    required this.sectionLabel,
    required this.row,
    required this.number,
    required this.rowLabel,
    required this.seatLabel,
    required this.tier,
    required this.tierLabel,
    required this.price,
  });

  /// Reads a seat from the widget, or returns null if it has no id.
  static SeatMap3DSeat? fromJson(Object? json) {
    if (json is! Map || json['id'] is! String) return null;
    return SeatMap3DSeat(
      id: json['id'] as String,
      section: _string(json['section']),
      sectionLabel: _string(json['sectionLabel'], _string(json['section'])),
      row: _int(json['row']),
      number: _int(json['number']),
      rowLabel: _string(json['rowLabel'], _string(json['row'])),
      seatLabel: _string(json['seatLabel'], _string(json['number'])),
      tier: _string(json['tier']),
      tierLabel: _string(json['tierLabel'], _string(json['tier'])),
      price: _int(json['price']),
    );
  }

  final String id;
  final String section;
  final String sectionLabel;
  final int row;
  final int number;

  /// The row as the venue's chart and the ticket print it (`12`, or `א` for a lettered row).
  final String rowLabel;

  /// The seat as printed (`7`, or `A1` for a named seat or wheelchair place).
  final String seatLabel;
  final String tier;
  final String tierLabel;

  /// Integer price in the minor unit of the event's currency (agorot for ILS, fils for AED).
  final int price;

  Map<String, Object?> toJson() => {
        'id': id,
        'section': section,
        'sectionLabel': sectionLabel,
        'row': row,
        'number': number,
        'rowLabel': rowLabel,
        'seatLabel': seatLabel,
        'tier': tier,
        'tierLabel': tierLabel,
        'price': price,
      };

  @override
  String toString() => 'SeatMap3DSeat($sectionLabel, row $rowLabel, seat $seatLabel, $price)';
}

/// View mode: the seat whose view a visitor opened. Nothing is held or booked.
@immutable
class SeatMap3DViewedSeat {
  const SeatMap3DViewedSeat({
    required this.id,
    required this.section,
    required this.sectionLabel,
    required this.row,
    required this.number,
    required this.rowLabel,
    required this.seatLabel,
  });

  /// Reads a viewed seat from the widget, or returns null if it has no id.
  static SeatMap3DViewedSeat? fromJson(Object? json) {
    if (json is! Map || json['id'] is! String) return null;
    return SeatMap3DViewedSeat(
      id: json['id'] as String,
      section: _string(json['section']),
      sectionLabel: _string(json['sectionLabel'], _string(json['section'])),
      row: _int(json['row']),
      number: _int(json['number']),
      rowLabel: _string(json['rowLabel'], _string(json['row'])),
      seatLabel: _string(json['seatLabel'], _string(json['number'])),
    );
  }

  final String id;
  final String section;
  final String sectionLabel;
  final int row;
  final int number;

  /// The row as the venue's chart prints it (`12`, or `א` for a lettered row).
  final String rowLabel;

  /// The seat as printed (`7`, or `A1` for a named seat or wheelchair place).
  final String seatLabel;

  Map<String, Object?> toJson() => {
        'id': id,
        'section': section,
        'sectionLabel': sectionLabel,
        'row': row,
        'number': number,
        'rowLabel': rowLabel,
        'seatLabel': seatLabel,
      };

  @override
  String toString() => 'SeatMap3DViewedSeat($sectionLabel, row $rowLabel, seat $seatLabel)';
}

/// The buyer's selection, sent on every change and when the buyer presses "Continue".
@immutable
class SeatMap3DSelection {
  const SeatMap3DSelection({
    required this.holdId,
    required this.seats,
    required this.total,
    required this.currency,
    required this.expiresAt,
  });

  /// Reads a selection from the widget, or returns null if [json] isn't one.
  static SeatMap3DSelection? fromJson(Object? json) {
    if (json is! Map) return null;
    final seats = json['seats'];
    final expiresAt = _stringOrNull(json['expiresAt']);
    return SeatMap3DSelection(
      holdId: _stringOrNull(json['holdId']),
      seats: List.unmodifiable([
        if (seats is List)
          for (final seat in seats.map(SeatMap3DSeat.fromJson))
            if (seat != null) seat,
      ]),
      total: _int(json['total']),
      currency: _string(json['currency']),
      expiresAt: expiresAt == null ? null : DateTime.tryParse(expiresAt),
    );
  }

  /// The hold that reserves these seats, or null when nothing is selected. On checkout, send
  /// only this to your server, which verifies and books the hold with your secret key.
  final String? holdId;
  final List<SeatMap3DSeat> seats;

  /// Sum of the seat prices, as an integer in the minor unit of [currency].
  final int total;

  /// ISO 4217 code of the event's currency, such as `ILS` or `AED`.
  final String currency;

  /// When the hold expires, or null.
  final DateTime? expiresAt;

  bool get isEmpty => seats.isEmpty;

  Map<String, Object?> toJson() => {
        'holdId': holdId,
        'seats': [for (final seat in seats) seat.toJson()],
        'total': total,
        'currency': currency,
        'expiresAt': expiresAt?.toUtc().toIso8601String(),
      };

  @override
  String toString() => 'SeatMap3DSelection(hold: $holdId, ${seats.length} seats, $total $currency)';
}

/// The widget loaded the event, or in view mode the venue.
@immutable
class SeatMap3DReady {
  const SeatMap3DReady({
    required this.eventId,
    required this.eventName,
    required this.venueName,
    required this.langCode,
    this.mode = SeatMap3DMode.book,
    this.venueId = '',
    this.layoutId = '',
  });

  static SeatMap3DReady? fromJson(Object? json) {
    if (json is! Map) return null;
    return SeatMap3DReady(
      eventId: _string(json['eventId']),
      eventName: _string(json['eventName']),
      venueName: _string(json['venueName']),
      langCode: _string(json['lang']),
      mode: SeatMap3DMode.fromCode(_stringOrNull(json['mode'])),
      venueId: _string(json['venueId']),
      layoutId: _string(json['layoutId']),
    );
  }

  /// The event's id; empty in view mode when a venue is shown without an event.
  final String eventId;

  /// The event's name; empty in view mode when a venue is shown without an event.
  final String eventName;
  final String venueName;

  /// The language the widget shows, as its code.
  final String langCode;

  /// The mode the widget runs in, as the app asked.
  final SeatMap3DMode mode;

  /// The venue shown (`ven_...`).
  final String venueId;

  /// The venue's layout shown (`lay_...`).
  final String layoutId;

  /// The language the widget shows, or null for a code this version doesn't know.
  SeatMap3DLang? get lang => SeatMap3DLang.fromCode(langCode);

  @override
  String toString() => 'SeatMap3DReady($eventId, $eventName, $venueName, $langCode, ${mode.code})';
}

/// Something went wrong, such as `invalid_options` (no key, no event, or a bad origin).
@immutable
class SeatMap3DError {
  const SeatMap3DError({required this.code, required this.message});

  static SeatMap3DError? fromJson(Object? json) {
    if (json is! Map) return null;
    return SeatMap3DError(code: _string(json['code'], 'unknown'), message: _string(json['message']));
  }

  final String code;
  final String message;

  @override
  String toString() => 'SeatMap3DError($code: $message)';
}
