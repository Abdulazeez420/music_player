import ActivityKit
import Foundation

/// ActivityKit attributes for the Now Playing Live Activity / Dynamic Island.
///
/// To show this in the Dynamic Island you must also create a Widget Extension
/// target in Xcode (File → New → Target → Widget Extension) and implement an
/// `ActivityConfiguration<NowPlayingActivityAttributes>` widget there.
@available(iOS 16.1, *)
struct NowPlayingActivityAttributes: ActivityAttributes {
    /// Dynamic part of the activity — updated as playback changes.
    public struct ContentState: Codable, Hashable {
        var title: String
        var artist: String
        var albumArtUrl: String?
        var isPlaying: Bool
    }

    /// Static part — set once when the activity starts.
    var songId: String
}
