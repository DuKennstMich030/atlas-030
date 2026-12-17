import Flutter
import UIKit

/// Plugin-free platform bridge for ATLAS 030.
///
/// Appended to the generated AppDelegate.swift by tool/apply_platform_bridge.py
/// so no Xcode project edits are needed.
final class AtlasPlatformBridge: NSObject, FlutterPlugin, UIDocumentPickerDelegate {
  static let channelName = "com.dukennstmich030.atlas030/platform_bridge"
  private static let staleAfter: TimeInterval = 10 * 60
  private var pendingPick: (json: Bool, result: FlutterResult)?

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: channelName,
      binaryMessenger: registrar.messenger()
    )
    registrar.addMethodCallDelegate(AtlasPlatformBridge(), channel: channel)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    if call.method == "pickJsonFileText" || call.method == "pickMapImageBytes" {
      guard pendingPick == nil, let presenter = Self.topViewController() else {
        result(FlutterError(code: "picker_unavailable", message: nil, details: nil))
        return
      }
      let json = call.method == "pickJsonFileText"
      let picker = UIDocumentPickerViewController(
        documentTypes: [json ? "public.json" : "public.image"], in: .import
      )
      pendingPick = (json, result)
      picker.delegate = self
      presenter.present(picker, animated: true)
      return
    }
    guard call.method == "sharePngBytes" else {
      result(FlutterMethodNotImplemented)
      return
    }
    guard
      let arguments = call.arguments as? [String: Any],
      let payload = arguments["bytes"] as? FlutterStandardTypedData,
      !payload.data.isEmpty
    else {
      result(FlutterError(code: "invalid_args", message: "PNG bytes are missing.", details: nil))
      return
    }
    let text = arguments["text"] as? String ?? ""
    let directory = FileManager.default.temporaryDirectory
    Self.pruneStaleCards(in: directory)
    let fileUrl = directory.appendingPathComponent(
      Self.sanitizedFileName(arguments["fileName"] as? String)
    )
    do {
      try payload.data.write(to: fileUrl, options: .atomic)
    } catch {
      result(FlutterError(code: "io_error", message: error.localizedDescription, details: nil))
      return
    }
    guard let presenter = Self.topViewController() else {
      result(FlutterError(code: "no_view_controller", message: "No visible view controller.", details: nil))
      return
    }
    let activity = UIActivityViewController(
      activityItems: [fileUrl, text],
      applicationActivities: nil
    )
    // iPads present the sheet as a popover, which needs an anchor.
    if let popover = activity.popoverPresentationController {
      popover.sourceView = presenter.view
      popover.sourceRect = CGRect(
        x: presenter.view.bounds.midX,
        y: presenter.view.bounds.midY,
        width: 0,
        height: 0
      )
      popover.permittedArrowDirections = []
    }
    presenter.present(activity, animated: true)
    result(true)
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    pendingPick?.result(nil)
    pendingPick = nil
  }

  func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
    guard let pick = pendingPick else { return }
    pendingPick = nil
    guard let url = urls.first else {
      pick.result(nil)
      return
    }
    DispatchQueue.global(qos: .userInitiated).async {
      do {
        let limit = (pick.json ? 5 : 3) * 1024 * 1024
        let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize
        guard let size = size, size <= limit else {
          DispatchQueue.main.async {
            pick.result(FlutterError(code: "size_limit", message: nil, details: nil))
          }
          return
        }
        let data = try Data(contentsOf: url, options: .mappedIfSafe)
        DispatchQueue.main.async {
          if pick.json {
            pick.result(String(data: data, encoding: .utf8))
          } else {
            pick.result(FlutterStandardTypedData(bytes: data))
          }
        }
      } catch {
        DispatchQueue.main.async {
          pick.result(FlutterError(code: "read_failed", message: nil, details: nil))
        }
      }
    }
  }

  private static func sanitizedFileName(_ raw: String?) -> String {
    let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "._-"))
    let cleaned = String(
      (raw ?? "").unicodeScalars.map { scalar -> Character in
        scalar.isASCII && allowed.contains(scalar) ? Character(scalar) : "_"
      }
    ).trimmingCharacters(in: CharacterSet(charactersIn: "._"))
    let name = String((cleaned.isEmpty ? "atlas030_card" : cleaned).prefix(80))
    return name.lowercased().hasSuffix(".png") ? name : name + ".png"
  }

  /// Removes cards from earlier shares so the temporary folder stays small.
  private static func pruneStaleCards(in directory: URL) {
    let manager = FileManager.default
    guard let files = try? manager.contentsOfDirectory(
      at: directory,
      includingPropertiesForKeys: [.contentModificationDateKey],
      options: [.skipsHiddenFiles]
    ) else { return }
    let cutoff = Date().addingTimeInterval(-staleAfter)
    for file in files where file.pathExtension == "png" && file.lastPathComponent.hasPrefix("atlas030_") {
      let values = try? file.resourceValues(forKeys: [.contentModificationDateKey])
      if let modified = values?.contentModificationDate, modified < cutoff {
        try? manager.removeItem(at: file)
      }
    }
  }

  private static func topViewController() -> UIViewController? {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    let active = scenes.filter { $0.activationState == .foregroundActive }
    let windows = (active.isEmpty ? scenes : active).flatMap { $0.windows }
    var controller = (windows.first { $0.isKeyWindow } ?? windows.first)?.rootViewController
    while let presented = controller?.presentedViewController {
      controller = presented
    }
    return controller
  }
}
