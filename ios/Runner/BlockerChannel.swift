import FamilyControls
import Flutter
import StoreKit
import SwiftUI
import UIKit
import UserNotifications

/// iOS side of `uz.fokus/blocker` (lib/core/blocker.dart).
enum BlockerChannel {
  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: "uz.fokus/blocker", binaryMessenger: registrar.messenger())
    channel.setMethodCallHandler { call, result in
      Task { @MainActor in await handle(call, result) }
    }
  }

  @MainActor
  private static func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) async {
    let args = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "permissions":
      let settings = await UNUserNotificationCenter.current().notificationSettings()
      result(["screenTime": FocusEnforcer.authorized, "notifications": settings.authorizationStatus == .authorized])
    case "requestPermission":
      await requestPermission(args["kind"] as? String)
      result(nil)
    case "applyConfig":
      do {
        try FocusEnforcer.save(configJson: args["config"] as? String ?? "")
        result(nil)
      } catch {
        result(FlutterError(code: "bad_config", message: String(describing: error), details: nil))
      }
    case "startSession":
      if let s = FocusEnforcer.session, s.strict, s.remaining > 0 {
        result(FlutterError(code: "strict", message: "a strict session is running", details: nil))
        return
      }
      let total = (args["ms"] as? NSNumber)?.doubleValue ?? 0
      let now = Date().timeIntervalSince1970
      FocusEnforcer.session = FocusSession(
        startedAt: now, total: total / 1000, end: now + total / 1000, pausedRemaining: nil,
        blockAll: args["blockAll"] as? Bool ?? false, strict: args["strict"] as? Bool ?? false
      )
      result(nil)
    case "pauseSession":
      if var s = FocusEnforcer.session, !s.strict, s.running {
        s.pausedRemaining = s.remaining
        FocusEnforcer.session = s
      }
      result(nil)
    case "resumeSession":
      if var s = FocusEnforcer.session, let left = s.pausedRemaining {
        s.pausedRemaining = nil
        s.end = Date().timeIntervalSince1970 + left
        FocusEnforcer.session = s
      }
      result(nil)
    case "stopSession":
      if let s = FocusEnforcer.session, !s.strict || s.remaining == 0 { FocusEnforcer.session = nil }
      result(nil)
    case "state":
      // A finished session: forget it and take the shields down even if the extension was late.
      if let s = FocusEnforcer.session, s.remaining == 0 { FocusEnforcer.session = nil }
      result(state())
    case "pickApps":
      pickApps(args, result)
    case "selections":
      result(Dictionary(uniqueKeysWithValues: FocusEnforcer.Pick.allCases.map {
        ($0.rawValue, FocusEnforcer.count(FocusEnforcer.selection($0)))
      }))
    case "subscribed":
      let ids = Set(args["ids"] as? [String] ?? [])
      var active = false
      for await entitlement in StoreKit.Transaction.currentEntitlements {
        if case .verified(let t) = entitlement, ids.contains(t.productID), t.revocationDate == nil { active = true }
      }
      result(active)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private static func state() -> [String: Any] {
    var out: [String: Any] = ["exhausted": FocusEnforcer.limitReached ? [FocusEnforcer.limitKey] : []]
    if let s = FocusEnforcer.session {
      out["session"] = [
        "startedAt": Int(s.startedAt * 1000), "totalMs": Int(s.total * 1000), "remainingMs": Int(s.remaining * 1000),
        "paused": s.pausedRemaining != nil, "strict": s.strict,
      ] as [String: Any]
    }
    return out
  }

  @MainActor
  private static func requestPermission(_ kind: String?) async {
    switch kind {
    case "screenTime":
      do {
        try await AuthorizationCenter.shared.requestAuthorization(for: .individual)
        FocusEnforcer.rulesChanged()
      } catch {
        NSLog("FOKUS: Screen Time was not authorized: %@", String(describing: error))
      }
    case "notifications":
      let center = UNUserNotificationCenter.current()
      if await center.notificationSettings().authorizationStatus == .notDetermined {
        _ = try? await center.requestAuthorization(options: [.alert, .sound, .badge])
      } else if let url = URL(string: UIApplication.openSettingsURLString) {
        await UIApplication.shared.open(url)
      }
    default:
      if let url = URL(string: UIApplication.openSettingsURLString) { await UIApplication.shared.open(url) }
    }
  }

  @MainActor
  private static func pickApps(_ args: [String: Any], _ result: @escaping FlutterResult) {
    guard let pick = FocusEnforcer.Pick(rawValue: args["kind"] as? String ?? ""), let top = topViewController() else {
      result(FlutterError(code: "bad_args", message: "nothing to pick for", details: nil))
      return
    }
    let max = (args["max"] as? NSNumber)?.intValue
    var host: UIViewController?
    let view = PickerView(
      selection: FocusEnforcer.selection(pick),
      title: args["title"] as? String ?? "", done: args["done"] as? String ?? "OK", cancel: args["cancel"] as? String ?? "Cancel"
    ) { picked in
      host?.dismiss(animated: true)
      host = nil
      if let picked {
        // A whole category is many apps, so it never fits a free plan's cap.
        if let max, FocusEnforcer.count(picked) > max || !picked.categoryTokens.isEmpty {
          result(-1)
          return
        }
        if picked.applicationTokens.count > FocusEnforcer.maxShielded || picked.webDomainTokens.count > FocusEnforcer.maxShielded {
          result(-2)
          return
        }
        FocusEnforcer.save(picked, as: pick)
      }
      result(FocusEnforcer.count(FocusEnforcer.selection(pick)))
    }
    let controller = UIHostingController(rootView: view)
    controller.isModalInPresentation = true
    host = controller
    top.present(controller, animated: true)
  }

  @MainActor
  private static func topViewController() -> UIViewController? {
    let window = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows).first(where: \.isKeyWindow)
    var top = window?.rootViewController
    while let presented = top?.presentedViewController { top = presented }
    return top
  }

  private struct PickerView: View {
    @State var selection: FamilyActivitySelection
    let title: String
    let done: String
    let cancel: String
    let onFinish: (FamilyActivitySelection?) -> Void

    var body: some View {
      NavigationView {
        FamilyActivityPicker(selection: $selection)
          .navigationTitle(title)
          .navigationBarTitleDisplayMode(.inline)
          .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button(cancel) { onFinish(nil) } }
            ToolbarItem(placement: .confirmationAction) { Button(done) { onFinish(selection) } }
          }
      }
      .navigationViewStyle(.stack)
    }
  }
}
