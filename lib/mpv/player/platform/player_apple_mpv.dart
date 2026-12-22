import '../player_native.dart';
import '../video_rect_support.dart';

/// Kino addition: upstream's iOS/macOS mpv backend, plus [VideoRectSupport].
///
/// Upstream's Apple video layer always fills the window; Kino also shows video
/// inside watch-party tiles, so the layer follows the [Video] widget's bounds
/// (`setVideoRect` / `vyseSetVideoRect` in Runner/MpvPlayer, marked "Kino").
class PlayerAppleMpv extends PlayerNative with VideoRectSupport {
  PlayerAppleMpv();
}
