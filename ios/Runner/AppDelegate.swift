import AVFoundation
import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let familyVoiceChannelName = "nhac_con/family_voice"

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

    // Flutter returns an optional registrar. Unwrap it before using its messenger;
    // otherwise Swift cannot infer the MethodChannel handler's parameter types.
    guard let registrar = engineBridge.pluginRegistry.registrar(
      forPlugin: "FamilyVoiceNotificationSound"
    ) else {
      assertionFailure("Could not create registrar for FamilyVoiceNotificationSound")
      return
    }

    let channel = FlutterMethodChannel(
      name: familyVoiceChannelName,
      binaryMessenger: registrar.messenger()
    )

    channel.setMethodCallHandler { [weak self] (call: FlutterMethodCall, result: @escaping FlutterResult) in
      guard call.method == "prepareNotificationSound" else {
        result(FlutterMethodNotImplemented)
        return
      }

      guard
        let arguments = call.arguments as? [String: Any],
        let sourcePath = arguments["path"] as? String,
        let voiceId = arguments["voiceId"] as? String
      else {
        result(FlutterError(
          code: "INVALID_ARGUMENTS",
          message: "Thiếu đường dẫn hoặc mã bản ghi âm.",
          details: nil
        ))
        return
      }

      guard let self = self else {
        result(FlutterError(
          code: "APP_DELEGATE_UNAVAILABLE",
          message: "Không thể khởi tạo bộ xử lý âm thanh thông báo.",
          details: nil
        ))
        return
      }

      do {
        let soundName = try self.prepareNotificationSound(
          sourcePath: sourcePath,
          voiceId: voiceId
        )
        result(soundName)
      } catch {
        let nsError = error as NSError
        result(FlutterError(
          code: "SOUND_PREPARATION_FAILED",
          message: nsError.localizedDescription,
          details: nil
        ))
      }
    }
  }

  // Converts the app's recorded M4A/AAC file to a CAF/Linear PCM file.
  // iOS custom notification sounds must be in a supported format and shorter than 30 seconds.
  private func prepareNotificationSound(sourcePath: String, voiceId: String) throws -> String {
    let sourceURL = URL(fileURLWithPath: sourcePath)
    guard FileManager.default.fileExists(atPath: sourceURL.path) else {
      throw NSError(
        domain: "FamilyVoiceNotificationSound",
        code: 1,
        userInfo: [NSLocalizedDescriptionKey: "Không tìm thấy file ghi âm đã chọn."]
      )
    }

    let inputFile = try AVAudioFile(forReading: sourceURL)
    let sampleRate = inputFile.processingFormat.sampleRate
    guard sampleRate > 0 else {
      throw NSError(
        domain: "FamilyVoiceNotificationSound",
        code: 2,
        userInfo: [NSLocalizedDescriptionKey: "Không đọc được tần số lấy mẫu của bản ghi âm."]
      )
    }

    let duration = Double(inputFile.length) / sampleRate
    guard duration > 0 && duration < 30.0 else {
      throw NSError(
        domain: "FamilyVoiceNotificationSound",
        code: 3,
        userInfo: [NSLocalizedDescriptionKey: "Âm thanh thông báo iPhone phải dài hơn 0 và ngắn hơn 30 giây."]
      )
    }

    let safeVoiceId = voiceId.unicodeScalars.map { scalar -> String in
      let character = Character(scalar)
      return character.isASCII && (character.isLetter || character.isNumber || character == "-" || character == "_")
        ? String(character)
        : "_"
    }.joined()
    let fileName = "family_voice_\(safeVoiceId).caf"

    let libraryURL = try FileManager.default.url(
      for: .libraryDirectory,
      in: .userDomainMask,
      appropriateFor: nil,
      create: true
    )
    let soundsDirectory = libraryURL.appendingPathComponent("Sounds", isDirectory: true)
    try FileManager.default.createDirectory(
      at: soundsDirectory,
      withIntermediateDirectories: true,
      attributes: nil
    )
    let outputURL = soundsDirectory.appendingPathComponent(fileName)

    // Reuse a converted file when it is at least as new as the source recording.
    let sourceAttributes = try? FileManager.default.attributesOfItem(atPath: sourceURL.path)
    let outputAttributes = try? FileManager.default.attributesOfItem(atPath: outputURL.path)
    let sourceDate = sourceAttributes?[.modificationDate] as? Date
    let outputDate = outputAttributes?[.modificationDate] as? Date

    if
      FileManager.default.fileExists(atPath: outputURL.path),
      let sourceDate,
      let outputDate,
      outputDate >= sourceDate
    {
      return fileName
    }

    if FileManager.default.fileExists(atPath: outputURL.path) {
      try FileManager.default.removeItem(at: outputURL)
    }

    // AVAudioFile decodes the M4A/AAC input to its PCM processing format.
    // CAF stores that PCM data in a notification-compatible container.
    let format = inputFile.processingFormat
    let outputFile = try AVAudioFile(
      forWriting: outputURL,
      settings: format.settings,
      commonFormat: format.commonFormat,
      interleaved: format.isInterleaved
    )

    let bufferCapacity: AVAudioFrameCount = 4096
    guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: bufferCapacity) else {
      throw NSError(
        domain: "FamilyVoiceNotificationSound",
        code: 4,
        userInfo: [NSLocalizedDescriptionKey: "Không thể tạo bộ đệm chuyển đổi âm thanh."]
      )
    }

    do {
      while true {
        try inputFile.read(into: buffer, frameCount: bufferCapacity)
        if buffer.frameLength == 0 {
          break
        }
        try outputFile.write(from: buffer)
      }
    } catch {
      try? FileManager.default.removeItem(at: outputURL)
      throw error
    }

    return fileName
  }
}
