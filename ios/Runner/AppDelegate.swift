import ActivityKit
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)

    // iOS 16.1+ Live Activity / Dynamic Island channel.
    if #available(iOS 16.1, *) {
      setupLiveActivityChannel()
    }

    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  // ── Live Activity channel ────────────────────────────────────────────────

  @available(iOS 16.1, *)
  private func setupLiveActivityChannel() {
    guard let controller = window?.rootViewController as? FlutterViewController
    else { return }

    let channel = FlutterMethodChannel(
      name: "com.example.sungs/live_activity",
      binaryMessenger: controller.binaryMessenger
    )

    var currentActivityId: String?

    channel.setMethodCallHandler { call, result in
      let args = call.arguments as? [String: Any] ?? [:]
      switch call.method {

      case "start":
        Task {
          do {
            let attrs = NowPlayingActivityAttributes(
              songId: args["songId"] as? String ?? UUID().uuidString
            )
            let state = NowPlayingActivityAttributes.ContentState(
              title:       args["title"]       as? String ?? "",
              artist:      args["artist"]      as? String ?? "",
              albumArtUrl: args["albumArtUrl"] as? String,
              isPlaying:   args["isPlaying"]   as? Bool   ?? false
            )
            let activity = try Activity<NowPlayingActivityAttributes>.request(
              attributes:   attrs,
              contentState: state,
              pushType:     nil
            )
            currentActivityId = activity.id
            result(activity.id)
          } catch {
            result(FlutterError(
              code: "START_FAILED",
              message: error.localizedDescription,
              details: nil
            ))
          }
        }

      case "update":
        Task {
          guard let id = currentActivityId else { result(nil); return }
          let state = NowPlayingActivityAttributes.ContentState(
            title:       args["title"]       as? String ?? "",
            artist:      args["artist"]      as? String ?? "",
            albumArtUrl: args["albumArtUrl"] as? String,
            isPlaying:   args["isPlaying"]   as? Bool   ?? false
          )
          for activity in Activity<NowPlayingActivityAttributes>.activities
          where activity.id == id {
            await activity.update(using: state)
          }
          result(nil)
        }

      case "end":
        Task {
          guard let id = currentActivityId else { result(nil); return }
          currentActivityId = nil
          for activity in Activity<NowPlayingActivityAttributes>.activities
          where activity.id == id {
            await activity.end(dismissalPolicy: .immediate)
          }
          result(nil)
        }

      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }
}
