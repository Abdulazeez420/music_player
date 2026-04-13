class ApiConstants {
  ApiConstants._();

  // ── JioSaavn (unofficial open-source API — saavn.dev) ───────────────────
  /// Base URL for the open-source JioSaavn proxy.
  /// saavn.dev expired — using the community Vercel deployment instead.
  static const String jiosaavnBaseUrl = 'https://jiosaavn-api-privatecvc2.vercel.app';

  /// Search songs endpoint: GET /search/songs?query=&limit=
  static const String jiosaavnSearchPath = '/search/songs';

  /// Preferred audio quality to pick from the downloadUrl array.
  static const String preferredQuality = '320kbps';

  // ── Method Channel ───────────────────────────────────────────────────────
  static const String methodChannelName    = 'com.example.music/local_audio';
  static const String getLocalSongsMethod  = 'getLocalSongs';
  static const String getAlbumArtMethod    = 'getAlbumArtBytes';
}
