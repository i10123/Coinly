import Flutter
import UIKit
import Vision

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let channel = FlutterMethodChannel(
      name: "coinly/receipt_ocr",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    channel.setMethodCallHandler { call, result in
      guard call.method == "recognize" || call.method == "detectCodes" else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard let path = call.arguments as? String, !path.isEmpty else {
        result(FlutterError(code: "receipt_ocr", message: "Missing image path", details: nil))
        return
      }
      DispatchQueue.global(qos: .userInitiated).async {
        let response: Any
        do {
          let handler = VNImageRequestHandler(url: URL(fileURLWithPath: path), options: [:])
          if call.method == "detectCodes" {
            let request = VNDetectBarcodesRequest()
            try handler.perform([request])
            let codes = (request.results ?? []).compactMap { $0.payloadStringValue }
            DispatchQueue.main.async { result(codes) }
            return
          }
          let request = VNRecognizeTextRequest()
          request.recognitionLevel = .accurate
          if #available(iOS 16.0, *) {
            request.revision = VNRecognizeTextRequestRevision3
            request.automaticallyDetectsLanguage = true
          }
          let supported = try request.supportedRecognitionLanguages()
          let preferred = ["ru-RU", "en-US"].filter { supported.contains($0) }
          if !preferred.isEmpty {
            request.recognitionLanguages = preferred
          }
          try handler.perform([request])
          response = (request.results ?? []).compactMap {
            $0.topCandidates(1).first?.string
          }.joined(separator: "\n")
        } catch {
          response = FlutterError(code: "receipt_ocr", message: "Could not read receipt", details: nil)
        }
        DispatchQueue.main.async { result(response) }
      }
    }
  }
}
