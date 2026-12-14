/// The SeatMap3D 3D "view from your seat" picker for Flutter apps.
///
/// Put a [SeatMap3D] on your event screen. When the buyer presses "Continue", send the hold id
/// from [SeatMap3D.onCheckout] to your server, which verifies and books it with your secret key.
library;

export 'src/models.dart';
export 'src/seatmap3d_widget.dart' show SeatMap3D, SeatMap3DController;
