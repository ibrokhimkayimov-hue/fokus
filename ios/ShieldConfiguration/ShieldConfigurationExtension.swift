import ManagedSettings
import ManagedSettingsUI
import UIKit

/// FOKUS's own screen over a blocked app, in the language chosen in the app.
class ShieldConfigurationExtension: ShieldConfigurationDataSource {
  override func configuration(shielding application: Application) -> ShieldConfiguration { make() }
  override func configuration(shielding application: Application, in category: ActivityCategory) -> ShieldConfiguration { make() }
  override func configuration(shielding webDomain: WebDomain) -> ShieldConfiguration { make() }
  override func configuration(shielding webDomain: WebDomain, in category: ActivityCategory) -> ShieldConfiguration { make() }

  private func make() -> ShieldConfiguration {
    let texts = FocusEnforcer.config?.texts ?? [:]
    let (symbol, body): (String, String?) = switch FocusEnforcer.reason {
    case .session: ("timer", texts["sessionBodyShort"])
    case .schedule: ("calendar", texts["scheduleBody"])
    case .limit: ("hourglass", texts["limitBody"])
    }
    let mint = UIColor(red: 0.29, green: 0.95, blue: 0.72, alpha: 1)
    let icon = UIImage(systemName: symbol, withConfiguration: UIImage.SymbolConfiguration(pointSize: 56, weight: .bold))?
      .withTintColor(mint, renderingMode: .alwaysOriginal)
    return ShieldConfiguration(
      backgroundBlurStyle: .systemUltraThinMaterialDark,
      backgroundColor: UIColor(red: 0.04, green: 0.05, blue: 0.14, alpha: 0.94),
      icon: icon,
      title: ShieldConfiguration.Label(text: texts["blockTitle"] ?? "FOKUS", color: .white),
      subtitle: ShieldConfiguration.Label(text: body ?? "", color: UIColor(white: 1, alpha: 0.75)),
      primaryButtonLabel: ShieldConfiguration.Label(text: texts["blockButton"] ?? "OK", color: .white),
      primaryButtonBackgroundColor: UIColor(red: 0.36, green: 0.30, blue: 0.96, alpha: 1)
    )
  }
}
