import AVFoundation
import Flutter
import UIKit
import Vision

/// Frontkamera mit Körpererkennung für die Bewegungsspiele. An Flutter gehen
/// nur die Körperpunkte, Bilder werden weder gespeichert noch verschickt.
final class BodyCamera: NSObject, FlutterStreamHandler, AVCaptureVideoDataOutputSampleBufferDelegate {
  /// Reihenfolge wie `Joint` in lib/bewegung/body.dart.
  private static let joints: [VNHumanBodyPoseObservation.JointName] = [
    .nose, .leftShoulder, .rightShoulder, .leftElbow, .rightElbow, .leftWrist, .rightWrist,
    .leftHip, .rightHip, .leftKnee, .rightKnee, .leftAnkle, .rightAnkle,
  ]

  let session = AVCaptureSession()
  private let queue = DispatchQueue(label: "bewegung.kamera")
  private let output = AVCaptureVideoDataOutput()
  private var ready = false
  private var sink: FlutterEventSink?
  /// Mitte der verfolgten Person und wann sie zuletzt zu sehen war.
  private var place: CGPoint?
  private var seen = 0.0

  static func register(with registrar: FlutterPluginRegistrar) {
    let camera = BodyCamera()
    FlutterMethodChannel(name: "lernspiele/koerper", binaryMessenger: registrar.messenger())
      .setMethodCallHandler { call, result in
        switch call.method {
        case "start": camera.start(result)
        case "stop": camera.stop(); result(nil)
        default: result(FlutterMethodNotImplemented)
        }
      }
    FlutterEventChannel(name: "lernspiele/koerper/punkte", binaryMessenger: registrar.messenger())
      .setStreamHandler(camera)
    registrar.register(BodyPreviewFactory(camera: camera), withId: "lernspiele/kamerabild")
  }

  // MARK: Start und Stopp

  private func start(_ result: @escaping FlutterResult) {
    AVCaptureDevice.requestAccess(for: .video) { ok in
      guard ok else { return DispatchQueue.main.async { result("denied") } }
      self.queue.async {
        if !self.ready { self.ready = self.setup() }
        if self.ready {
          self.place = nil
          self.session.startRunning()
        }
        DispatchQueue.main.async {
          UIApplication.shared.isIdleTimerDisabled = self.ready
          result(self.ready ? nil : "missing")
        }
      }
    }
  }

  private func stop() {
    UIApplication.shared.isIdleTimerDisabled = false
    queue.async { if self.session.isRunning { self.session.stopRunning() } }
  }

  func turn(_ orientation: AVCaptureVideoOrientation) {
    queue.async {
      guard let c = self.output.connection(with: .video) else { return }
      if c.isVideoOrientationSupported, c.videoOrientation != orientation {
        c.videoOrientation = orientation
        self.place = nil
      }
    }
  }

  private func setup() -> Bool {
    // Automatisches Mitschwenken würde den Ausschnitt ständig ändern.
    AVCaptureDevice.centerStageControlMode = .app
    AVCaptureDevice.isCenterStageEnabled = false
    let device = AVCaptureDevice.DiscoverySession(
      deviceTypes: [.builtInUltraWideCamera, .builtInWideAngleCamera], mediaType: .video, position: .front
    ).devices.first
    guard let device, let input = try? AVCaptureDeviceInput(device: device) else { return false }
    session.beginConfiguration()
    defer { session.commitConfiguration() }
    session.automaticallyConfiguresApplicationAudioSession = false
    session.sessionPreset = .inputPriority
    guard session.canAddInput(input), session.canAddOutput(output) else { return false }
    session.addInput(input)
    output.alwaysDiscardsLateVideoFrames = true
    output.videoSettings = [
      kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarFullRange
    ]
    output.setSampleBufferDelegate(self, queue: queue)
    session.addOutput(output)
    if let c = output.connection(with: .video), c.isVideoMirroringSupported {
      c.automaticallyAdjustsVideoMirroring = false
      c.isVideoMirrored = true
    }

    // Größter Blickwinkel, darunter das kleinste ausreichende Bild.
    func width(_ f: AVCaptureDevice.Format) -> Int32 {
      CMVideoFormatDescriptionGetDimensions(f.formatDescription).width
    }
    let format = device.formats.filter { f in
      (960...1920).contains(width(f))
        && f.videoSupportedFrameRateRanges.contains { $0.maxFrameRate >= 30 }
        && CMFormatDescriptionGetMediaSubType(f.formatDescription) == kCVPixelFormatType_420YpCbCr8BiPlanarFullRange
    }.max { a, b in
      abs(a.videoFieldOfView - b.videoFieldOfView) > 1
        ? a.videoFieldOfView < b.videoFieldOfView : width(a) > width(b)
    }
    if let format, (try? device.lockForConfiguration()) != nil {
      device.activeFormat = format
      device.activeVideoMinFrameDuration = CMTime(value: 1, timescale: 30)
      // Kurz belichten, damit Hände und Füße nicht verwischen.
      let limit = CMTime(value: 1, timescale: 90)
      if limit > format.minExposureDuration { device.activeMaxExposureDuration = limit }
      device.unlockForConfiguration()
    }
    return true
  }

  // MARK: Auswertung

  func captureOutput(_ o: AVCaptureOutput, didOutput sample: CMSampleBuffer, from c: AVCaptureConnection) {
    guard let image = CMSampleBufferGetImageBuffer(sample) else { return }
    let time = CMSampleBufferGetPresentationTimeStamp(sample).seconds
    let aspect = Double(CVPixelBufferGetWidth(image)) / Double(CVPixelBufferGetHeight(image))
    let request = VNDetectHumanBodyPoseRequest()
    try? VNImageRequestHandler(cvPixelBuffer: image, orientation: .up).perform([request])
    let people = (request.results ?? []).compactMap { person -> [CGPoint?]? in
      guard let all = try? person.recognizedPoints(.all) else { return nil }
      let points = Self.joints.map { j in all[j].flatMap { $0.confidence > 0.25 ? $0.location : nil } }
      return points.compactMap { $0 }.count >= 5 ? points : nil
    }
    var values = [time, aspect]
    for p in pick(people, time) ?? [] {
      values += p.map { [Double($0.x), Double($0.y)] } ?? [.nan, .nan]
    }
    let data = values.withUnsafeBufferPointer { FlutterStandardTypedData(float64: Data(buffer: $0)) }
    DispatchQueue.main.async { self.sink?(data) }
  }

  /// Beim selben Kind bleiben, sonst die größte Person nehmen.
  private func pick(_ people: [[CGPoint?]], _ time: Double) -> [CGPoint?]? {
    func center(_ p: [CGPoint?]) -> CGPoint {
      let body = [p[1], p[2], p[7], p[8]].compactMap { $0 }, all = body.isEmpty ? p.compactMap { $0 } : body
      return CGPoint(x: all.map(\.x).reduce(0, +) / CGFloat(all.count), y: all.map(\.y).reduce(0, +) / CGFloat(all.count))
    }
    func size(_ p: [CGPoint?]) -> CGFloat {
      let y = p.compactMap { $0?.y }
      return y.max()! - y.min()!
    }
    if time - seen > 1.5 { place = nil }
    var best = people.max { size($0) < size($1) }
    if let place {
      func far(_ p: [CGPoint?]) -> CGFloat { hypot(center(p).x - place.x, center(p).y - place.y) }
      best = people.min { far($0) < far($1) }
      if let b = best, far(b) > 0.25 { best = nil }
    }
    if let best {
      place = center(best)
      seen = time
    }
    return best
  }

  // MARK: FlutterStreamHandler

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    sink = events
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    sink = nil
    return nil
  }
}

private final class BodyPreviewFactory: NSObject, FlutterPlatformViewFactory {
  private let camera: BodyCamera
  init(camera: BodyCamera) { self.camera = camera }

  func create(withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?) -> FlutterPlatformView {
    BodyPreview(frame: frame, camera: camera)
  }
}

/// Das Kamerabild. Dreht sich mit der Anzeige und dreht die Auswertung mit.
private final class BodyPreview: UIView, FlutterPlatformView {
  override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
  private var video: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
  private let camera: BodyCamera

  init(frame: CGRect, camera: BodyCamera) {
    self.camera = camera
    super.init(frame: frame)
    video.session = camera.session
    video.videoGravity = .resizeAspect
    UIDevice.current.beginGeneratingDeviceOrientationNotifications()
    NotificationCenter.default.addObserver(
      self, selector: #selector(turnedSoon), name: UIDevice.orientationDidChangeNotification, object: nil)
    // Die Verbindung zur Kamera gibt es erst, wenn sie läuft.
    NotificationCenter.default.addObserver(
      self, selector: #selector(turnedSoon), name: .AVCaptureSessionDidStartRunning, object: camera.session)
  }

  required init?(coder: NSCoder) { nil }

  deinit { UIDevice.current.endGeneratingDeviceOrientationNotifications() }

  func view() -> UIView { self }

  override func layoutSubviews() {
    super.layoutSubviews()
    turned()
  }

  override func didMoveToWindow() {
    super.didMoveToWindow()
    turned()
  }

  @objc private func turnedSoon() {
    DispatchQueue.main.async { [weak self] in self?.turned() }
    // Die Anzeige dreht sich etwas später als das Gerät.
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in self?.turned() }
  }

  private func turned() {
    guard let shown = window?.windowScene?.interfaceOrientation else { return }
    let orientation: AVCaptureVideoOrientation
    switch shown {
    case .landscapeLeft: orientation = .landscapeLeft
    case .landscapeRight: orientation = .landscapeRight
    case .portraitUpsideDown: orientation = .portraitUpsideDown
    default: orientation = .portrait
    }
    if let c = video.connection, c.isVideoOrientationSupported { c.videoOrientation = orientation }
    camera.turn(orientation)
  }
}
