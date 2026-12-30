import DeviceActivity
import FamilyControls
import Foundation
import ManagedSettings

/// The rules as Dart writes them (AppState.nativeConfig). Same meaning as Rules.kt on Android.
struct FocusConfig: Codable {
  struct Schedule: Codable {
    let title: String
    let days: [Int]
    let date: String?
    let start: Int
    let end: Int

    private func occurs(on day: Date) -> Bool {
      days.isEmpty ? date == FocusEnforcer.dayKey(day) : days.contains(FocusEnforcer.isoWeekday(day))
    }

    func active(at now: Date) -> Bool {
      let c = Calendar.current.dateComponents([.hour, .minute], from: now)
      let minute = (c.hour ?? 0) * 60 + (c.minute ?? 0)
      if start < end { return occurs(on: now) && minute >= start && minute < end }
      let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: now) ?? now
      return (minute >= start && occurs(on: now)) || (minute < end && occurs(on: yesterday))
    }

    private var onceDay: Date? {
      let parts = (date ?? "").split(separator: "-").compactMap { Int($0) }
      guard parts.count == 3 else { return nil }
      return Calendar.current.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }

    /// The next starts and ends of this item after [now].
    func transitions(after now: Date) -> [Date] {
      let calendar = Calendar.current
      let today = calendar.startOfDay(for: now)
      // A one-time item may be months away, a weekly one always shows up within a week.
      let candidates: [Date] = days.isEmpty
        ? [onceDay].compactMap { $0 }
        : (-1 ... 7).compactMap { calendar.date(byAdding: .day, value: $0, to: today) }.filter { occurs(on: $0) }
      return candidates.flatMap { day -> [Date] in
        guard let from = calendar.date(byAdding: .minute, value: start, to: day),
              let to = calendar.date(byAdding: .minute, value: start < end ? end : end + 1440, to: day) else { return [] }
        return [from, to].filter { $0 > now }
      }
    }
  }

  let enabled: Bool
  let iosLimitMinutes: Int
  let schedules: [Schedule]
  let texts: [String: String]
}

struct FocusSession: Codable {
  let startedAt: Double
  let total: Double
  var end: Double
  var pausedRemaining: Double?
  let blockAll: Bool
  let strict: Bool

  // shortcut: iOS shares no reboot-proof monotonic clock with extensions, so the
  // wall clock counts here; changing the phone's time can end a session early.
  var remaining: Double { pausedRemaining ?? min(max(end - Date().timeIntervalSince1970, 0), total) }
  var running: Bool { pausedRemaining == nil && remaining > 0 }
}

enum FocusReason: String { case session, schedule, limit }

/// Shared by the app and its extensions through the App Group. Shields set
/// through ManagedSettings are kept by the system: they hold with the app
/// closed, after a reboot and offline.
enum FocusEnforcer {
  static let appGroup = "group.uz.fokus.app"
  static let limitKey = "ios.limited"
  static let limitActivity = DeviceActivityName("fokus.limit")
  static let transitionPrefix = "fokus.t."

  /// The user's choices in Apple's picker: opaque tokens only this phone can read.
  enum Pick: String, CaseIterable { case blocked, limited, allowed }

  private enum Key {
    static let config = "config"
    static let session = "session"
    static let reached = "limit.reached_day"
    static let watchedLimit = "limit.watched"
    static let reason = "shield.reason"
  }

  /// Apple allows about 20 monitored activities per app and none shorter than 15 minutes.
  private static let maxTransitions = 12
  private static let minInterval: TimeInterval = 15 * 60

  private static let defaults = UserDefaults(suiteName: appGroup) ?? .standard
  private static let store = ManagedSettingsStore()
  /// The used-up limit has a store of its own: one store shields at most [maxShielded] apps.
  private static let limitStore = ManagedSettingsStore(named: ManagedSettingsStore.Name("limit"))
  static let maxShielded = 50

  /// For the screens only: extensions and a cold start may read "not determined" although access was given.
  static var authorized: Bool { AuthorizationCenter.shared.authorizationStatus == .approved }

  // MARK: stored state

  static var config: FocusConfig? { read(Key.config) }

  static func save(configJson: String) throws {
    let data = Data(configJson.utf8)
    _ = try JSONDecoder().decode(FocusConfig.self, from: data)
    defaults.set(data, forKey: Key.config)
    rulesChanged()
  }

  static var session: FocusSession? {
    get { read(Key.session) }
    set {
      defaults.set(newValue.flatMap { try? JSONEncoder().encode($0) }, forKey: Key.session)
      rulesChanged()
    }
  }

  static func selection(_ pick: Pick) -> FamilyActivitySelection {
    // An allowed category has to come as its apps, exceptions are given per app.
    read("pick." + pick.rawValue) ?? FamilyActivitySelection(includeEntireCategory: pick == .allowed)
  }

  static func save(_ selection: FamilyActivitySelection, as pick: Pick) {
    defaults.set(try? JSONEncoder().encode(selection), forKey: "pick." + pick.rawValue)
    rulesChanged()
  }

  static func count(_ s: FamilyActivitySelection) -> Int {
    s.applicationTokens.count + s.categoryTokens.count + s.webDomainTokens.count
  }

  private static func read<T: Decodable>(_ key: String) -> T? {
    defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(T.self, from: $0) }
  }

  // MARK: enforcement

  static var limitReached: Bool {
    (config?.iosLimitMinutes ?? 0) > 0 && defaults.string(forKey: Key.reached) == dayKey(Date())
  }

  static var reason: FocusReason { FocusReason(rawValue: defaults.string(forKey: Key.reason) ?? "") ?? .session }

  /// Puts up exactly the shields the rules want right now.
  static func apply() {
    let config = self.config
    let session = self.session
    let enabled = config?.enabled ?? false
    let running = session?.running ?? false

    // Apple's own switch: during a strict session no app can be deleted.
    store.application.denyAppRemoval = running && session?.strict == true ? true : nil

    if enabled, running, session?.blockAll == true {
      defaults.set(FocusReason.session.rawValue, forKey: Key.reason)
      let allowed = selection(.allowed)
      store.shield.applications = nil
      store.shield.applicationCategories = .all(except: allowed.applicationTokens)
      store.shield.webDomains = nil
      store.shield.webDomainCategories = .all(except: allowed.webDomainTokens)
      return
    }

    let limited = enabled && limitReached
    let scheduled = enabled && config?.schedules.contains(where: { $0.active(at: Date()) }) == true
    let blocked = enabled && (running || scheduled)
    if blocked {
      defaults.set((running ? FocusReason.session : .schedule).rawValue, forKey: Key.reason)
    } else if limited {
      defaults.set(FocusReason.limit.rawValue, forKey: Key.reason)
    }
    shield(limitStore, limited ? selection(.limited) : nil)
    shield(store, blocked ? selection(.blocked) : nil)
  }

  private static func shield(_ store: ManagedSettingsStore, _ picked: FamilyActivitySelection?) {
    let apps = picked?.applicationTokens ?? []
    let categories = picked?.categoryTokens ?? []
    let domains = picked?.webDomainTokens ?? []
    store.shield.applications = apps.isEmpty ? nil : apps
    store.shield.applicationCategories = categories.isEmpty ? nil : .specific(categories)
    store.shield.webDomains = domains.isEmpty ? nil : domains
    store.shield.webDomainCategories = nil
  }

  static func rulesChanged() {
    watchLimit()
    apply()
    scheduleTransitions()
  }

  /// Wakes the monitor extension at the end of the session and at the plan's
  /// next starts and ends. Each wake-up lines up the following ones.
  static func scheduleTransitions() {
    let center = DeviceActivityCenter()
    center.stopMonitoring(center.activities.filter { $0.rawValue.hasPrefix(transitionPrefix) })
    let now = Date()
    var moments = Set<Date>()
    if let s = session, s.running { moments.insert(Date(timeIntervalSince1970: s.end)) }
    if let config, config.enabled { config.schedules.forEach { moments.formUnion($0.transitions(after: now)) } }
    let parts: Set<Calendar.Component> = [.year, .month, .day, .hour, .minute, .second]
    for moment in moments.sorted().prefix(maxTransitions) {
      // One second late, so the rule has really ended when the extension looks.
      let start = moment.addingTimeInterval(1)
      let schedule = DeviceActivitySchedule(
        intervalStart: Calendar.current.dateComponents(parts, from: start),
        intervalEnd: Calendar.current.dateComponents(parts, from: start.addingTimeInterval(minInterval)),
        repeats: false
      )
      monitor(center, DeviceActivityName(transitionPrefix + String(Int(moment.timeIntervalSince1970))), schedule)
    }
  }

  // MARK: daily limit

  private struct WatchedLimit: Codable, Equatable {
    let minutes: Int
    let picked: FamilyActivitySelection
  }

  /// Restarting the monitor counts from zero again, so it happens only when the limit really changed.
  private static func watchLimit() {
    let center = DeviceActivityCenter()
    let minutes = config?.iosLimitMinutes ?? 0
    let picked = selection(.limited)
    let wanted = minutes > 0 && count(picked) > 0
    let next = wanted ? WatchedLimit(minutes: minutes, picked: picked) : nil
    let old: WatchedLimit? = read(Key.watchedLimit)
    guard next != old else { return }
    center.stopMonitoring([limitActivity])
    // A used-up limit stays used up when it is only made shorter.
    let shorter = next != nil && old?.picked == next?.picked && minutes <= (old?.minutes ?? 0)
    if !shorter { defaults.removeObject(forKey: Key.reached) }
    defaults.removeObject(forKey: Key.watchedLimit)
    guard wanted else { return }
    let threshold = DateComponents(hour: minutes / 60, minute: minutes % 60)
    let event: DeviceActivityEvent
    if #available(iOS 17.4, *) {
      event = DeviceActivityEvent(
        applications: picked.applicationTokens, categories: picked.categoryTokens, webDomains: picked.webDomainTokens,
        threshold: threshold, includesPastActivity: true
      )
    } else {
      event = DeviceActivityEvent(
        applications: picked.applicationTokens, categories: picked.categoryTokens, webDomains: picked.webDomainTokens,
        threshold: threshold
      )
    }
    let day = DeviceActivitySchedule(
      intervalStart: DateComponents(hour: 0, minute: 0, second: 0),
      intervalEnd: DateComponents(hour: 23, minute: 59, second: 59),
      repeats: true
    )
    // Remembered only once it works, so that a failure is tried again at the next change.
    if monitor(center, limitActivity, day, [DeviceActivityEvent.Name("limit"): event]) {
      defaults.set(next.flatMap { try? JSONEncoder().encode($0) }, forKey: Key.watchedLimit)
    }
  }

  static func limitWasReached() {
    defaults.set(dayKey(Date()), forKey: Key.reached)
    apply()
  }

  // MARK: helpers

  @discardableResult
  private static func monitor(
    _ center: DeviceActivityCenter, _ name: DeviceActivityName, _ schedule: DeviceActivitySchedule,
    _ events: [DeviceActivityEvent.Name: DeviceActivityEvent] = [:]
  ) -> Bool {
    do {
      try center.startMonitoring(name, during: schedule, events: events)
      return true
    } catch {
      NSLog("FOKUS: monitoring %@ failed: %@", name.rawValue, String(describing: error))
      return false
    }
  }

  static func isoWeekday(_ day: Date) -> Int { (Calendar.current.component(.weekday, from: day) + 5) % 7 + 1 }

  static func dayKey(_ day: Date) -> String {
    let c = Calendar.current.dateComponents([.year, .month, .day], from: day)
    return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
  }
}
