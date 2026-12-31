import AVFoundation
import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let notificationSoundChannelName = "nhac_con/ios_notification_sounds"

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    if #available(iOS 10.0, *) {
      UNUserNotificationCenter.current().delegate = self
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    // Register on the same implicit engine used by the Flutter application.
    guard let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "NhacConNotificationSound") else {
      return
    }
    let channel = FlutterMethodChannel(
      name: notificationSoundChannelName,
      binaryMessenger: registrar.messenger()
    )
    channel.setMethodCallHandler { [weak self] call, result in
      guard call.method == "prepareNotificationSound" else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard
        let arguments = call.arguments as? [String: Any],
        let voiceId = arguments["voiceId"] as? String,
        let sourcePath = arguments["sourcePath"] as? String
      else {
        result(FlutterError(code: "INVALID_ARGUMENT", message: "Thiếu voiceId hoặc sourcePath", details: nil))
        return
      }
      do {
        let filename = try self?.prepareNotificationSound(voiceId: voiceId, sourcePath: sourcePath)
        result(filename)
      } catch {
        result(FlutterError(code: "SOUND_PREPARATION_FAILED", message: error.localizedDescription, details: nil))
      }
    }
  }

  /// Converts the app's existing AAC/M4A recording to a Linear PCM CAF file.
  /// iOS notification sounds must be in an accepted format and shorter than
  /// 30 seconds. The original recording is never modified or deleted.
  private func prepareNotificationSound(voiceId: String, sourcePath: String) throws -> String {
    let sourceURL = URL(fileURLWithPath: sourcePath).standardizedFileURL
    guard FileManager.default.fileExists(atPath: sourceURL.path) else {
      throw NSError(domain: "NhacConSound", code: 1,
                    userInfo: [NSLocalizedDescriptionKey: "Không tìm thấy bản ghi giọng nói đã chọn."])
    }

    // Restrict input to the app's family_voice directory to avoid accepting
    // arbitrary file paths from Flutter arguments.
    let documentsURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].standardizedFileURL
    let allowedDirectory = documentsURL.appendingPathComponent("family_voice", isDirectory: true).standardizedFileURL
    let allowedPrefix = allowedDirectory.path.hasSuffix("/") ? allowedDirectory.path : allowedDirectory.path + "/"
    guard sourceURL.path.hasPrefix(allowedPrefix) else {
      throw NSError(domain: "NhacConSound", code: 2,
                    userInfo: [NSLocalizedDescriptionKey: "Đường dẫn bản ghi không thuộc thư viện giọng nói của NHẮC CON."])
    }

    let inputFile = try AVAudioFile(forReading: sourceURL)
    let inputFormat = inputFile.processingFormat
    let duration = Double(inputFile.length) / inputFormat.sampleRate
    guard duration > 0, duration < 30 else {
      throw NSError(domain: "NhacConSound", code: 3,
                    userInfo: [NSLocalizedDescriptionKey: "Âm thanh thông báo iPhone phải ngắn hơn 30 giây. Bản ghi gốc vẫn được giữ nguyên."])
    }

    let libraryURL = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask)[0]
    let soundsDirectory = libraryURL.appendingPathComponent("Sounds", isDirectory: true)
    try FileManager.default.createDirectory(at: soundsDirectory, withIntermediateDirectories: true)

    // Stable filename per voice record. A fresh conversion replaces any old
    // converted copy without touching the user's original M4A file.
    let safeId = voiceId.unicodeScalars.map { scalar -> String in
      CharacterSet.alphanumerics.contains(scalar) ? String(scalar) : "_"
    }.joined()
    let filename = "nhac_con_voice_\(safeId).caf"
    let destinationURL = soundsDirectory.appendingPathComponent(filename)
    let temporaryURL = soundsDirectory.appendingPathComponent(".\(filename).tmp.caf")
    try? FileManager.default.removeItem(at: temporaryURL)

    // AVAudioFile decodes AAC/M4A to PCM while reading. Writing the decoded
    // PCM stream into CAF gives UserNotifications a supported Linear PCM file.
    let outputSettings: [String: Any] = [
      AVFormatIDKey: kAudioFormatLinearPCM,
      AVSampleRateKey: inputFormat.sampleRate,
      AVNumberOfChannelsKey: Int(inputFormat.channelCount),
      AVLinearPCMBitDepthKey: 16,
      AVLinearPCMIsFloatKey: false,
      AVLinearPCMIsBigEndianKey: false,
      AVLinearPCMIsNonInterleaved: false
    ]
    do {
      let outputFile = try AVAudioFile(forWriting: temporaryURL, settings: outputSettings)
      let converter = AVAudioConverter(from: inputFormat, to: outputFile.processingFormat)
      guard let converter = converter else {
        throw NSError(domain: "NhacConSound", code: 4,
                      userInfo: [NSLocalizedDescriptionKey: "Không thể chuyển đổi định dạng âm thanh trên iPhone."])
      }

      let chunkFrames: AVAudioFrameCount = 16_384
      while inputFile.framePosition < inputFile.length {
      let remaining = inputFile.length - inputFile.framePosition
      let framesToRead = AVAudioFrameCount(min(Int64(chunkFrames), remaining))
      guard let inputBuffer = AVAudioPCMBuffer(pcmFormat: inputFormat, frameCapacity: framesToRead) else {
        throw NSError(domain: "NhacConSound", code: 5,
                      userInfo: [NSLocalizedDescriptionKey: "Không tạo được vùng đệm âm thanh."])
      }
      try inputFile.read(into: inputBuffer, frameCount: framesToRead)
      var suppliedInput = false
      var conversionError: NSError?
      let outputCapacity = AVAudioFrameCount(ceil(Double(inputBuffer.frameLength) *
        outputFile.processingFormat.sampleRate / inputFormat.sampleRate)) + 32
      guard let outputBuffer = AVAudioPCMBuffer(
        pcmFormat: outputFile.processingFormat,
        frameCapacity: max(outputCapacity, 1)
      ) else {
        throw NSError(domain: "NhacConSound", code: 6,
                      userInfo: [NSLocalizedDescriptionKey: "Không tạo được âm thanh đầu ra."])
      }
      let status = converter.convert(to: outputBuffer, error: &conversionError) { _, inputStatus in
        if suppliedInput {
          inputStatus.pointee = .noDataNow
          return nil
        }
        suppliedInput = true
        inputStatus.pointee = .haveData
        return inputBuffer
      }
      if let conversionError = conversionError { throw conversionError }
      if status == .error {
        throw NSError(domain: "NhacConSound", code: 7,
                      userInfo: [NSLocalizedDescriptionKey: "Chuyển đổi âm thanh thất bại."])
      }
        if outputBuffer.frameLength > 0 { try outputFile.write(from: outputBuffer) }
      }
    }

    // The AVAudioFile writer has left scope, so its file handle is closed before
    // the completed temporary CAF is moved to the final notification filename.
    try? FileManager.default.removeItem(at: destinationURL)
    try FileManager.default.moveItem(at: temporaryURL, to: destinationURL)
    return filename
  }
}
