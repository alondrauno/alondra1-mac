import Foundation

/// The UI resources (notes editor, brand images). SwiftPM's generated `Bundle.module` only looks next to the
/// executable's bundle root, which is wrong inside a macOS .app (resources live in Contents/Resources), so the
/// bundle is located here first: Contents/Resources (macOS .app), the app root (iOS), then SwiftPM's own lookup.
enum UIResources {
    static let bundleName = "Alondra1Kit_Alondra1UI.bundle"
    static let bundle: Bundle = {
        let candidates = [Bundle.main.resourceURL, Bundle.main.bundleURL].compactMap { $0?.appendingPathComponent(bundleName) }
        for url in candidates { if let b = Bundle(url: url) { return b } }
        return Bundle.module
    }()
}
