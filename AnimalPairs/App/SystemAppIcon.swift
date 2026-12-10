import AnimalPairsCore
import UIKit

/// The real Home Screen icon, through Apple's public alternate icon API.
///
/// The icons themselves come from the asset catalog: the primary `AppIcon`
/// set ("Primary App Icon Set Name") and the `AppIcon-Christmas` set
/// ("Alternate App Icon Sets"). Xcode writes the matching `CFBundleIcons`
/// entries into the built Info.plist; they are not edited by hand.
///
/// iOS shows its own "You have changed the icon for Animal Pairs" alert after
/// each change. The app cannot hide it and does not try to. An app that is
/// not running cannot change its icon: the change happens the next time the
/// app is opened and active.
@MainActor
final class SystemAppIcon: AlternateIconControlling {
    var supportsAlternateIcons: Bool { UIApplication.shared.supportsAlternateIcons }
    var alternateIconName: String? { UIApplication.shared.alternateIconName }
    var canChangeIconNow: Bool { UIApplication.shared.applicationState == .active }

    func setAlternateIconName(_ name: String?, completion: @escaping @MainActor (Error?) -> Void) {
        Task { @MainActor in
            do {
                try await UIApplication.shared.setAlternateIconName(name)
                completion(nil)
            } catch {
                completion(error)
            }
        }
    }
}
