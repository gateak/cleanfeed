// Configures the shared audio session for background video and audio playback.
import AVFoundation

@MainActor
public enum AudioSession {
  public static func enableBackgroundPlayback() {
    let session = AVAudioSession.sharedInstance()
    try? session.setCategory(.playback, mode: .moviePlayback, options: [])
    try? session.setActive(true)
  }
}
