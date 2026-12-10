import Foundation

/// The Home Screen icon that goes with each look.
///
/// The everyday icon is the app's primary icon (the `AppIcon` set, which is
/// also the App Store listing icon). The Christmas icon is a bundled
/// alternate icon (the `AppIcon-Christmas` set, listed in the app target's
/// "Alternate App Icon Sets" build setting). Apple's API names the
/// primary icon `nil`.
public enum SeasonalAppIcon {
    /// The alternate icon set's name, as given to the build setting
    /// `ASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES`.
    public static let christmasIconName = "AppIcon-Christmas"

    /// The icon to show with `theme`: `nil` means the primary everyday icon.
    public static func iconName(for theme: AppTheme) -> String? {
        switch theme {
        case .classic: nil
        case .christmas: christmasIconName
        }
    }
}

/// The part of `UIApplication` that changes the Home Screen icon, so the
/// reconciling logic is tested without UIKit.
@MainActor
public protocol AlternateIconControlling: AnyObject {
    /// `UIApplication.supportsAlternateIcons`.
    var supportsAlternateIcons: Bool { get }
    /// `UIApplication.alternateIconName`: `nil` while the primary icon shows.
    var alternateIconName: String? { get }
    /// The app is in the foreground and active. iOS refuses icon changes
    /// from an app that is not, so requests wait until it is.
    var canChangeIconNow: Bool { get }
    /// `UIApplication.setAlternateIconName(_:completionHandler:)`. The
    /// completion is called on the main actor; `nil` means success. iOS
    /// shows its own alert after a change (it cannot be suppressed).
    func setAlternateIconName(_ name: String?, completion: @escaping @MainActor (Error?) -> Void)
}

/// Brings the Home Screen icon in line with the wanted icon, asking iOS only
/// when the icon really has to change, so Apple's "You have changed the
/// icon" alert is never repeated for nothing.
///
/// Never throws and never stops the game: an unsupported device, an app that
/// is not active, or a failed request just leaves the icon as it is. A
/// waiting request is made at the next trigger (launch, return to the
/// foreground, a change of season); a refused one only after the app returns
/// to the foreground (`allowRetry`) or when a different icon is wanted.
@MainActor
public final class AppIconReconciler {
    public enum Outcome: Equatable, Sendable {
        /// The device cannot change icons (`supportsAlternateIcons` false).
        case unsupported
        /// The wanted icon is already showing: nothing asked.
        case alreadyShowing
        /// The app is not active: nothing asked yet.
        case waitingUntilActive
        /// An earlier request is still running; the latest wish is applied
        /// when it finishes.
        case waitingForEarlierRequest
        /// iOS refused this icon before; it is asked again only after
        /// `allowRetry()` (the app came back to the foreground).
        case waitingAfterError
        /// iOS was asked to change the icon.
        case requested
    }

    private let controller: AlternateIconControlling
    /// The icon asked for by the request that is still running (the outer
    /// optional is "no request"; the inner `nil` is the primary icon).
    private var requestInFlight: String??
    /// The latest wanted icon, in the same form.
    private var wanted: String??
    /// The icon iOS last refused, in the same form.
    private var refused: String??
    /// iOS has not answered the last request yet.
    public var isRequestRunning: Bool { requestInFlight != nil }
    /// The last error iOS reported, kept for diagnostics only.
    public private(set) var lastError: String?
    /// How many times iOS was asked (for tests and diagnostics).
    public private(set) var requestCount = 0

    public init(controller: AlternateIconControlling) {
        self.controller = controller
    }

    /// Asks iOS for `iconName` (`nil` = primary) unless it already shows.
    @discardableResult
    public func reconcile(to iconName: String?) -> Outcome {
        wanted = .some(iconName)
        guard controller.supportsAlternateIcons else { return .unsupported }
        if requestInFlight != nil { return .waitingForEarlierRequest }
        guard controller.alternateIconName != iconName else { return .alreadyShowing }
        if refused == .some(iconName) { return .waitingAfterError }
        guard controller.canChangeIconNow else { return .waitingUntilActive }
        requestInFlight = .some(iconName)
        requestCount += 1
        controller.setAlternateIconName(iconName) { [weak self] error in
            self?.finished(error: error)
        }
        return .requested
    }

    /// Lets an icon that iOS refused be asked for again (called when the app
    /// returns to the foreground), without retrying on every screen change.
    public func allowRetry() {
        refused = nil
    }

    private func finished(error: Error?) {
        let asked = requestInFlight
        requestInFlight = nil
        lastError = error.map { String(describing: $0) }
        refused = error == nil ? nil : asked
        // The wish changed while iOS was busy (e.g. the season turned):
        // follow it now. After a failure, wait for the next trigger instead
        // of asking again straight away.
        if error == nil, let wanted, wanted != (asked ?? nil) {
            reconcile(to: wanted)
        }
    }
}
