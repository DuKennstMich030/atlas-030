import Flutter
import UIKit

/// Plugin-free share bridge for ATLAS 030 share cards.
///
/// Appended to the generated AppDelegate.swift by tool/apply_platform_bridge.py
/// so no Xcode project edits are needed.
final class AtlasPlatformBridge: NSObject, FlutterPlugin {
  static let channelName = "com.dukennstmich030.atlas030/platform_bridge"
  private static let staleAfter: TimeInterval = 10 * 60

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: channelName,
      binaryMessenger: registrar.messenger()
    )
    registrar.addMethodCallDelegate(AtlasPlatformBridge(), channel: channel)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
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
    for file in files where file.lastPathComponent.hasPrefix("atlas030_") {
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
