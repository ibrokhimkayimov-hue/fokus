import DeviceActivity

/// Woken by the system with the app closed: when a session or a plan item
/// starts or ends, at midnight, and when the daily limit is used up.
class ActivityMonitorExtension: DeviceActivityMonitor {
  override func intervalDidStart(for activity: DeviceActivityName) {
    super.intervalDidStart(for: activity)
    FocusEnforcer.apply()
  }

  override func intervalDidEnd(for activity: DeviceActivityName) {
    super.intervalDidEnd(for: activity)
    guard activity.rawValue.hasPrefix(FocusEnforcer.transitionPrefix) else { return }
    FocusEnforcer.apply()
    FocusEnforcer.scheduleTransitions()
  }

  override func eventDidReachThreshold(_ event: DeviceActivityEvent.Name, activity: DeviceActivityName) {
    super.eventDidReachThreshold(event, activity: activity)
    if activity == FocusEnforcer.limitActivity { FocusEnforcer.limitWasReached() }
  }
}
