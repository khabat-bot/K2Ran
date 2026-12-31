// K2Ran native iOS sound engine.
// Injected into ios/Runner/AppDelegate.swift by tool/prepare_ios.sh.
// Preloads small AVAudioPlayer voice pools so game events never touch files or
// platform asset loading while playing. Music loops on its own player.
final class K2Audio {
  static let shared = K2Audio()
  private let soundNames = [
    "jump", "double_jump", "dash", "shoot", "hit", "kill",
    "hurt", "land", "gate", "room", "death", "click"
  ]
  private let voiceCounts: [String: Int] = [
    "shoot": 4, "hit": 4, "kill": 4, "click": 2, "land": 2
  ]
  private var channel: FlutterMethodChannel?
  private var pools: [String: [AVAudioPlayer]] = [:]
  private var nextVoice: [String: Int] = [:]
  private var musicPlayer: AVAudioPlayer?
  private var musicEnabled = true
  private var preloaded = false

  func attach(binaryMessenger: FlutterBinaryMessenger?) {
    guard let messenger = binaryMessenger else { return }
    configureSession()
    let ch = FlutterMethodChannel(name: "k2ran/audio", binaryMessenger: messenger)
    ch.setMethodCallHandler { [weak self] call, result in
      self?.handle(call, result: result)
    }
    channel = ch
    NotificationCenter.default.addObserver(
      self,
      selector: #selector(handleActive),
      name: UIApplication.didBecomeActiveNotification,
      object: nil
    )
    preload()
  }

  @objc private func handleActive() {
    configureSession()
    if musicEnabled {
      startMusic()
    }
  }

  private func configureSession() {
    let session = AVAudioSession.sharedInstance()
    try? session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
    try? session.setActive(true)
  }

  private func assetURL(_ path: String) -> URL? {
    let key = FlutterDartProject.lookupKey(forAsset: path)
    return Bundle.main.url(forResource: key, withExtension: nil)
  }

  private func makePool(_ name: String) -> [AVAudioPlayer] {
    let voices = voiceCounts[name] ?? 3
    guard let url = assetURL("assets/sfx/\(name).wav") else { return [] }
    var players: [AVAudioPlayer] = []
    players.reserveCapacity(voices)
    for _ in 0..<voices {
      if let player = try? AVAudioPlayer(contentsOf: url) {
        player.prepareToPlay()
        players.append(player)
      }
    }
    return players
  }

  private func preload() {
    if preloaded { return }
    preloaded = true
    for name in soundNames {
      pools[name] = makePool(name)
    }
  }

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any]
    switch call.method {
    case "warmup":
      preload()
      result(nil)
    case "play":
      let name = args?["name"] as? String ?? ""
      let volumeValue = args?["volume"] as? Double ?? 0.5
      play(name, Float(volumeValue))
      result(nil)
    case "music":
      musicEnabled = args?["on"] as? Bool ?? true
      if musicEnabled {
        startMusic()
      } else {
        musicPlayer?.stop()
      }
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func play(_ name: String, _ volume: Float) {
    var pool = pools[name]
    if pool == nil || pool!.isEmpty {
      let fresh = makePool(name)
      pools[name] = fresh
      pool = fresh
    }
    guard let players = pool, !players.isEmpty else { return }
    let index = (nextVoice[name] ?? 0) % players.count
    nextVoice[name] = index + 1
    let player = players[index]
    player.volume = max(0.0, min(1.0, volume))
    player.currentTime = 0
    player.play()
  }

  private func startMusic() {
    if musicPlayer == nil {
      guard let url = assetURL("assets/sfx/music.wav"),
            let player = try? AVAudioPlayer(contentsOf: url) else { return }
      player.numberOfLoops = -1
      player.volume = 0.38
      player.prepareToPlay()
      musicPlayer = player
    }
    if let player = musicPlayer, !player.isPlaying {
      player.play()
    }
  }
}
