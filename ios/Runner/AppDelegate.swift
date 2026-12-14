import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var pendingResult: FlutterResult?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    let channel = FlutterMethodChannel(
      name: "com.cms.esic/aadhaar_face_rd",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )

    channel.setMethodCallHandler { [weak self] (call: FlutterMethodCall, result: @escaping FlutterResult) in
      guard let self = self else { return }

      switch call.method {
      case "isFaceRDInstalled":
        if let url = URL(string: "FaceRDLib://") {
          result(UIApplication.shared.canOpenURL(url))
        } else {
          result(false)
        }
      case "launchFaceRD":
        guard let args = call.arguments as? [String: Any],
              let xml = args["xml"] as? String else {
          result(FlutterError(code: "INVALID_ARGS", message: "XML string argument is missing", details: nil))
          return
        }

        guard let encodedXml = xml.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) else {
          result(FlutterError(code: "ENCODING_FAILED", message: "Failed to encode PID XML", details: nil))
          return
        }

        let urlString = "FaceRDLib://in.gov.uidai.rdservice.face.CAPTURE?request=\(encodedXml)"
        guard let url = URL(string: urlString) else {
          result(FlutterError(code: "INVALID_URL", message: "Invalid FaceRD URL", details: nil))
          return
        }

        if UIApplication.shared.canOpenURL(url) {
          self.pendingResult = result
          UIApplication.shared.open(url, options: [:]) { success in
            if !success {
              self.pendingResult = nil
              result(FlutterError(code: "LAUNCH_FAILED", message: "Failed to open Aadhaar FaceRD app", details: nil))
            }
          }
        } else {
          result(FlutterError(code: "NOT_INSTALLED", message: "Aadhaar FaceRD app is not installed", details: nil))
        }
      case "openExternalUrl":
        guard let args = call.arguments as? [String: Any],
              let urlString = args["url"] as? String,
              let url = URL(string: urlString) else {
          result(false)
          return
        }
        UIApplication.shared.open(url, options: [:]) { success in
          result(success)
        }
      default:
        result(FlutterMethodNotImplemented)
      }
    }

    let actionsChannel = FlutterMethodChannel(
      name: "com.cms.esic/appointment_actions",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )

    actionsChannel.setMethodCallHandler { [weak self] (call: FlutterMethodCall, result: @escaping FlutterResult) in
      guard let self = self else { return }

      switch call.method {
      case "shareWhatsApp":
        guard let args = call.arguments as? [String: Any],
              let text = args["text"] as? String else {
          result(FlutterError(code: "INVALID_ARGS", message: "Missing share text", details: nil))
          return
        }
        let encoded = text.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        if let whatsappUrl = URL(string: "whatsapp://send?text=\(encoded)"),
           UIApplication.shared.canOpenURL(whatsappUrl) {
          UIApplication.shared.open(whatsappUrl, options: [:]) { success in
            result(success)
          }
        } else {
          result(false)
        }

      case "shareText":
        guard let args = call.arguments as? [String: Any],
              let text = args["text"] as? String,
              let presenter = self.topViewController() else {
          result(false)
          return
        }
        let activityVC = UIActivityViewController(activityItems: [text], applicationActivities: nil)
        if let popover = activityVC.popoverPresentationController {
          popover.sourceView = presenter.view
          popover.sourceRect = CGRect(x: presenter.view.bounds.midX, y: presenter.view.bounds.midY, width: 0, height: 0)
          popover.permittedArrowDirections = []
        }
        presenter.present(activityVC, animated: true) {
          result(true)
        }

      case "printAppointment":
        guard let args = call.arguments as? [String: Any],
              let html = args["html"] as? String else {
          result(FlutterError(code: "INVALID_ARGS", message: "Missing HTML content", details: nil))
          return
        }
        let jobName = (args["jobName"] as? String) ?? "ESIC Appointment"
        guard UIPrintInteractionController.isPrintingAvailable else {
          result(false)
          return
        }
        let printController = UIPrintInteractionController.shared
        let printInfo = UIPrintInfo(dictionary: nil)
        printInfo.outputType = .general
        printInfo.jobName = jobName
        printController.printInfo = printInfo
        printController.printFormatter = UIMarkupTextPrintFormatter(markupText: html)
        printController.present(animated: true) { _, completed, error in
          if let error = error {
            result(FlutterError(code: "PRINT_ERROR", message: error.localizedDescription, details: nil))
          } else {
            result(completed || true)
          }
        }

      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private func topViewController() -> UIViewController? {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    let window = scenes.flatMap { $0.windows }.first(where: { $0.isKeyWindow }) ?? scenes.first?.windows.first
    var vc = window?.rootViewController
    while let presented = vc?.presentedViewController {
      vc = presented
    }
    return vc
  }

  override func application(
    _ app: UIApplication,
    open url: URL,
    options: [UIApplication.OpenURLOptionsKey: Any] = [:]
  ) -> Bool {
    let scheme = url.scheme?.lowercased() ?? ""
    if scheme == "facerdcallback" || scheme == "face_rddemo" {
      if let components = URLComponents(url: url, resolvingAgainstBaseURL: true),
         let queryItems = components.queryItems {
        for item in queryItems {
          let name = item.name.lowercased()
          if (name == "piddata" || name == "response" || name == "request"),
             let xmlVal = item.value, !xmlVal.isEmpty {
            pendingResult?(xmlVal)
            pendingResult = nil
            return true
          }
        }
      }

      if let pasteboardString = UIPasteboard.general.string,
         pasteboardString.contains("<PidData>") {
        pendingResult?(pasteboardString)
        pendingResult = nil
        return true
      }

      pendingResult?(FlutterError(
        code: "NO_XML_FOUND",
        message: "Redirect received but no PID XML found",
        details: nil
      ))
      pendingResult = nil
      return true
    }

    return super.application(app, open: url, options: options)
  }
}
