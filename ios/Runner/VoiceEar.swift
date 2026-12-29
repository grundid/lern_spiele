import AVFoundation
import Flutter
import Speech
import UIKit

/// Hört auf kurze Befehle, damit niemand zum Gerät laufen muss. Erkannt wird
/// nur auf dem Gerät: Kein Ton wird gespeichert oder verschickt.
final class VoiceEar: NSObject, FlutterStreamHandler {
  /// Nach so viel Stille beginnt ein neuer Satz (Sekunden).
  private static let pause = 1.0

  private let queue = DispatchQueue(label: "bewegung.ohr")
  private var sink: FlutterEventSink?
  /// Zählt Start und Stopp, damit eine späte Erlaubnis nichts mehr startet.
  private var wish = 0

  // Nur auf `queue`:
  private var recognizer: SFSpeechRecognizer?
  private var engine: AVAudioEngine?
  private var task: SFSpeechRecognitionTask?
  private var hints: [String] = []
  private var turn = 0
  /// Hört gerade weg, weil die App selbst spricht.
  private var muted = false
  private var last = ""
  /// So oft ist die Erkennung hintereinander sofort gescheitert.
  private var failures = 0

  // Der Ton kommt auf einem eigenen Thread.
  private let lock = NSLock()
  private var request: SFSpeechAudioBufferRecognitionRequest?

  static func register(with registrar: FlutterPluginRegistrar) {
    let ear = VoiceEar()
    FlutterMethodChannel(name: "lernspiele/sprache", binaryMessenger: registrar.messenger())
      .setMethodCallHandler { call, result in
        switch call.method {
        case "start": ear.start(call.arguments as? [String] ?? [], result)
        case "stop": ear.stop(); result(nil)
        case "mute": ear.mute(call.arguments as? Bool ?? false); result(nil)
        default: result(FlutterMethodNotImplemented)
        }
      }
    FlutterEventChannel(name: "lernspiele/sprache/worte", binaryMessenger: registrar.messenger())
      .setStreamHandler(ear)
  }

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    sink = events
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    sink = nil
    return nil
  }

  // MARK: Start und Stopp

  private func start(_ hints: [String], _ result: @escaping FlutterResult) {
    wish += 1
    let id = wish
    SFSpeechRecognizer.requestAuthorization { status in
      guard status == .authorized else { return DispatchQueue.main.async { result("denied") } }
      AVAudioSession.sharedInstance().requestRecordPermission { ok in
        DispatchQueue.main.async {
          guard ok else { return result("denied") }
          guard id == self.wish else { return result("stopped") }
          self.queue.async {
            self.hints = hints
            let running = self.open()
            DispatchQueue.main.async {
              if running, id == self.wish { ScreenAwake.hold("ohr", true) }
              result(running ? nil : "missing")
            }
          }
        }
      }
    }
  }

  private func stop() {
    wish += 1
    ScreenAwake.hold("ohr", false)
    queue.async { self.close() }
  }

  private func mute(_ on: Bool) {
    queue.async {
      guard on != self.muted else { return }
      self.muted = on
      if on {
        self.turn += 1
        self.task?.cancel()
        self.task = nil
        self.swap(nil)
      } else {
        self.listen()
      }
    }
  }

  private func open() -> Bool {
    close()
    muted = false
    let recognizer = self.recognizer ?? SFSpeechRecognizer(locale: Locale(identifier: "de-DE"))
    guard let recognizer, recognizer.supportsOnDeviceRecognition else { return false }
    let callbacks = OperationQueue()
    callbacks.underlyingQueue = queue
    recognizer.queue = callbacks
    self.recognizer = recognizer
    do {
      let audio = AVAudioSession.sharedInstance()
      try audio.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .mixWithOthers])
      try audio.setActive(true)
      let engine = AVAudioEngine()
      let format = engine.inputNode.outputFormat(forBus: 0)
      guard format.sampleRate > 0, format.channelCount > 0 else {
        close()
        return false
      }
      engine.inputNode.installTap(onBus: 0, bufferSize: 2048, format: format) { [weak self] buffer, _ in
        guard let self else { return }
        self.lock.lock()
        self.request?.append(buffer)
        self.lock.unlock()
      }
      engine.prepare()
      try engine.start()
      self.engine = engine
    } catch {
      close()
      return false
    }
    failures = 0
    listen()
    return true
  }

  private func close() {
    turn += 1
    task?.cancel()
    task = nil
    swap(nil)
    if let engine {
      engine.inputNode.removeTap(onBus: 0)
      engine.stop()
    }
    engine = nil
    // Wie in SoundService: neben anderer Musik, mit Stummschalter.
    let audio = AVAudioSession.sharedInstance()
    if audio.category == .playAndRecord {
      try? audio.setCategory(.ambient, mode: .default, options: .mixWithOthers)
    }
  }

  // MARK: Erkennen

  private func swap(_ new: SFSpeechAudioBufferRecognitionRequest?) {
    lock.lock()
    let old = request
    request = new
    lock.unlock()
    old?.endAudio()
  }

  /// Beginnt einen neuen Satz.
  private func listen() {
    guard let recognizer, engine != nil, !muted else { return }
    turn += 1
    let id = turn
    last = ""
    task?.cancel()
    let request = SFSpeechAudioBufferRecognitionRequest()
    request.requiresOnDeviceRecognition = true
    request.shouldReportPartialResults = true
    request.taskHint = .confirmation
    request.contextualStrings = hints
    swap(request)
    let began = Date()
    task = recognizer.recognitionTask(with: request) { [weak self] result, error in
      guard let self, id == self.turn else { return }
      if let text = result?.bestTranscription.formattedString, !text.isEmpty, text != self.last {
        self.last = text
        self.failures = 0
        DispatchQueue.main.async { self.sink?(text) }
        self.queue.asyncAfter(deadline: .now() + Self.pause) {
          if id == self.turn, text == self.last { self.listen() }
        }
      }
      if error != nil || result?.isFinal == true {
        let early = Date().timeIntervalSince(began) < 1
        if let error = error as NSError? {
          self.failures = early ? self.failures + 1 : 0
          // 201: Diktierfunktion und Siri sind ausgeschaltet.
          if self.failures == (error.code == 201 ? 1 : 3) {
            let info = "\(error.localizedDescription) (\(error.code))"
            DispatchQueue.main.async { self.sink?(FlutterError(code: "recognition", message: info, details: nil)) }
          }
        }
        // Scheitert es sofort, nicht ohne Pause weiterprobieren.
        let wait = early ? 1.5 : 0.05
        self.queue.asyncAfter(deadline: .now() + wait) {
          if id == self.turn { self.listen() }
        }
      }
    }
  }
}
