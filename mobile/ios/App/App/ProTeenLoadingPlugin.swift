import Capacitor
import UIKit

/// Keeps the launch screen up until the page has drawn the plan, so there's no blank moment in between
@objc(ProTeenLoadingPlugin)
public class ProTeenLoadingPlugin: CAPPlugin, CAPBridgedPlugin {
    public let identifier = "ProTeenLoadingPlugin"
    public let jsName = "ProTeenLoading"
    public let pluginMethods: [CAPPluginMethod] = [
        CAPPluginMethod(name: "done", returnType: CAPPluginReturnPromise)
    ]

    private var screen: UIView?
    private var shown = Date()

    func show(over view: UIView) {
        guard let screen = UIStoryboard(name: "LaunchScreen", bundle: nil).instantiateInitialViewController()?.view else { return }
        screen.frame = view.bounds
        screen.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        screen.layer.zPosition = 1 // above the tab bar, which is added later
        view.addSubview(screen)
        self.screen = screen
        shown = Date()
        // Never lock anyone out if the page fails to load
        DispatchQueue.main.asyncAfter(deadline: .now() + 10) { [weak self] in self?.hide() }
    }

    @objc func done(_ call: CAPPluginCall) {
        DispatchQueue.main.async {
            // Long enough to read, also when loading is instant
            let wait = max(0, 1.2 - Date().timeIntervalSince(self.shown))
            DispatchQueue.main.asyncAfter(deadline: .now() + wait) { self.hide() }
            call.resolve()
        }
    }

    private func hide() {
        guard let screen else { return }
        self.screen = nil
        UIView.animate(withDuration: 0.35, animations: { screen.alpha = 0 }, completion: { _ in screen.removeFromSuperview() })
    }
}
