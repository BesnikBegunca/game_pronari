/// Adresa e serverit online (Railway). Ndërroje pasi ta publikosh serverin,
/// ose jepe gjatë ndërtimit: flutter run --dart-define=PRONARI_SERVER=wss://.../ws
const String serverUrl = String.fromEnvironment(
  'PRONARI_SERVER',
  defaultValue: 'wss://pronari-server-production.up.railway.app/ws',
);

/// Emri i shërbimit për lojën pa internet (Multipeer). Duhet të përputhet me Info.plist.
const String nearbyServiceType = 'pronari';
