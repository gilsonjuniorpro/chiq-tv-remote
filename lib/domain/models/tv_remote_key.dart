/// Android KeyEvent keycodes matching the Android TV Remote Protocol v2
/// (`RemoteKeyCode` in `remotemessage.proto`) mapped to every button on the
/// physical CHiQ L32G5NW remote control.
enum TvRemoteKey {
  // Power & Audio
  power(26, 'Power'),
  mute(164, 'Mute'),
  volumeUp(24, 'Volume +'),
  volumeDown(25, 'Volume -'),

  // Number Pad
  num0(7, '0'),
  num1(8, '1'),
  num2(9, '2'),
  num3(10, '3'),
  num4(11, '4'),
  num5(12, '5'),
  num6(13, '6'),
  num7(14, '7'),
  num8(15, '8'),
  num9(16, '9'),
  info(165, 'INFO'),
  tvGuide(172, 'TV Guide'),

  // Navigation Cluster
  settings(176, 'Settings'),
  exit(111, 'Exit'),
  dpadUp(19, 'Up'),
  dpadDown(20, 'Down'),
  dpadLeft(21, 'Left'),
  dpadRight(22, 'Right'),
  dpadCenter(23, 'OK'),
  back(4, 'Back'),
  home(3, 'Home'),

  // Center & Channel Controls
  allApps(284, 'Apps'),
  tvInput(178, 'Source / Input'),
  channelUp(166, 'Channel +'),
  channelDown(167, 'Channel -'),

  // Media & TV Utility Cluster (bottom 3 rows on the CHiQ remote)
  teletext(233, 'Teletext'),
  usbMedia(226, 'USB Media'),
  audioTrack(222, 'Audio I/II'),
  subtitles(175, 'Subtitles'),
  mediaPlay(126, 'Play'),
  mediaPause(127, 'Pause'),
  mediaPlayPause(85, 'Play / Pause'),
  mediaStop(86, 'Stop'),
  mediaRecord(130, 'Record'),
  mediaRewind(89, 'Rewind'),
  mediaPrevious(88, 'Previous'),
  mediaNext(87, 'Next'),
  mediaFastForward(90, 'Fast Forward'),

  // Color Keys
  progRed(183, 'Red'),
  progGreen(184, 'Green'),
  progYellow(185, 'Yellow'),
  progBlue(186, 'Blue'),

  // Keyboard helpers
  enter(66, 'Enter'),
  backspace(67, 'Backspace'),
  search(84, 'Search');

  const TvRemoteKey(this.keyCode, this.label);

  /// Standard Android `KeyEvent.KEYCODE_*` integer value.
  final int keyCode;

  /// Human-readable label shown in feedback and accessibility tooltips.
  final String label;
}

/// Direction value for `RemoteKeyInject` (`RemoteDirection` enum).
enum RemoteKeyDirection {
  unknown(0),
  startLong(1),
  endLong(2),
  shortPress(3);

  const RemoteKeyDirection(this.wireValue);
  final int wireValue;
}

/// Streaming shortcut buttons visible on the CHiQ L32G5NW remote.
enum TvStreamingApp {
  netflix(
    label: 'NETFLIX',
    deepLink: 'https://www.netflix.com/title',
    packageName: 'com.netflix.ninja',
  ),
  youtube(
    label: 'YouTube',
    deepLink: 'https://www.youtube.com',
    packageName: 'com.google.android.youtube.tv',
  ),
  primeVideo(
    label: 'prime video',
    deepLink: 'https://app.primevideo.com',
    packageName: 'com.amazon.amazonvideo.livingroom',
  ),
  googlePlay(
    label: 'Google Play',
    deepLink: 'https://play.google.com/store',
    packageName: 'com.android.vending',
  );

  const TvStreamingApp({
    required this.label,
    required this.deepLink,
    required this.packageName,
  });

  final String label;
  final String deepLink;
  final String packageName;
}
