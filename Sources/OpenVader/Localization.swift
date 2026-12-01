import Foundation
import VaderKit

// Packaged apps store resources under Contents/Resources. SwiftPM also
// supports running the executable directly from its build directory.
private let localizationBundle = Bundle.main.url(
    forResource: "OpenVader_OpenVader", withExtension: "bundle"
).flatMap(Bundle.init(url:)) ?? .module

func localized(_ value: String.LocalizationValue) -> String {
    String(localized: value, bundle: localizationBundle)
}

// Some labels come from VaderKit, where the CLI also uses them.
func displayLabel(_ english: String) -> String {
    localizationBundle.localizedString(forKey: english, value: english, table: nil)
}

extension DeviceInfo {
    var displayBattery: String {
        if batteryState == .charging {
            return localized("\(batteryPercent) %, charging")
        }
        return displayLabel(batteryDescription)
    }
}

extension HostAction {
    var displayTitle: String {
        switch self {
        case .key(let key): localized("Key \(key.name)")
        case .mouse, .scroll: displayLabel(title)
        }
    }
}

extension ButtonBinding {
    func displayDescription(for source: ControllerKey) -> String {
        let base: String
        switch action {
        case .standard: base = displayLabel(source.name)
        case .remap(let key): base = displayLabel(key.name)
        case .macro: base = displayLabel("Macro")
        case .keyboardMouse: base = displayLabel("Keyboard/mouse (Windows only)")
        case .unknown(let raw): base = String(format: displayLabel("Unknown (0x%02X)"), raw)
        }
        guard let turbo else { return base }
        return base + localized(" · turbo \(String(turbo.frequency))/s")
    }
}

func displayError(_ error: Error) -> String {
    guard let error = error as? VaderError else { return error.localizedDescription }
    switch error {
    case .openFailed(let code):
        return localized("Could not open the controller's configuration interface (\(String(format: "0x%08X", code))).")
    case .writeFailed(let code):
        return localized("Sending to the controller failed (\(String(format: "0x%08X", code))).")
    case .noReply(let command):
        return String(format: displayLabel("The controller did not answer command 0x%02X."), command)
    case .transferStalled(let command, let received, let expected):
        return String(format: displayLabel("Transfer 0x%02X stalled after %d of %d packets."), command, received, expected)
    case .forbiddenCommand(let command):
        return String(format: displayLabel("Command 0x%02X is blocked because it can wipe or brick the controller."), command)
    case .verificationFailed(let detail):
        return localized("Read-back did not match what was written: \(displayLabel(detail))")
    default:
        return displayLabel(error.localizedDescription)
    }
}
