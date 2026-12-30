import Capacitor
import UIKit

/// Apple's own tab bar on top of the web view, so that iOS draws it as Liquid Glass.
/// Before iOS 26 the web tab bar is used instead.
@objc(ProTeenTabsPlugin)
public class ProTeenTabsPlugin: CAPPlugin, CAPBridgedPlugin, UITabBarDelegate {
    public let identifier = "ProTeenTabsPlugin"
    public let jsName = "ProTeenTabs"
    public let pluginMethods: [CAPPluginMethod] = [
        CAPPluginMethod(name: "show", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "select", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "hide", returnType: CAPPluginReturnPromise)
    ]

    private static let symbols = [
        "plan": "calendar", "meals": "fork.knife", "shopping": "cart.fill", "water": "drop.fill", "nutrition": "heart.fill"
    ]

    private var bar: UITabBar?
    private var ids: [String] = []

    /// {tabs: [{id, title}]}. Answers {native}. Pressing a tab sends "select" with {id}.
    @objc func show(_ call: CAPPluginCall) {
        guard #available(iOS 26.0, *) else {
            call.resolve(["native": false])
            return
        }
        let tabs = call.getArray("tabs") as? [JSObject] ?? []
        DispatchQueue.main.async {
            guard let view = self.bridge?.viewController?.view else {
                call.resolve(["native": false])
                return
            }
            let bar = self.bar ?? self.makeBar(in: view)
            self.ids = tabs.compactMap { $0["id"] as? String }
            bar.items = tabs.enumerated().map { index, tab in
                let symbol = Self.symbols[tab["id"] as? String ?? ""] ?? "circle"
                return UITabBarItem(title: tab["title"] as? String, image: UIImage(systemName: symbol), tag: index)
            }
            self.layout()
            call.resolve(["native": true])
        }
    }

    @objc func select(_ call: CAPPluginCall) {
        let id = call.getString("id")
        DispatchQueue.main.async {
            // Settings has no tab, so nothing is selected there
            self.bar?.selectedItem = self.ids.firstIndex { $0 == id }.flatMap { self.bar?.items?[$0] }
            call.resolve()
        }
    }

    /// {hidden}: out of the way while a sheet of the page is open
    @objc func hide(_ call: CAPPluginCall) {
        let hidden = call.getBool("hidden") ?? true
        DispatchQueue.main.async {
            if let bar = self.bar {
                bar.isUserInteractionEnabled = !hidden
                UIView.animate(withDuration: 0.2) { bar.alpha = hidden ? 0 : 1 }
            }
            call.resolve()
        }
    }

    public func tabBar(_ tabBar: UITabBar, didSelect item: UITabBarItem) {
        notifyListeners("select", data: ["id": ids[item.tag]])
    }

    private func makeBar(in view: UIView) -> UITabBar {
        let bar = UITabBar()
        bar.delegate = self
        bar.tintColor = UIColor { $0.userInterfaceStyle == .dark
            ? UIColor(red: 0.36, green: 0.75, blue: 0.54, alpha: 1) : UIColor(red: 0.18, green: 0.48, blue: 0.31, alpha: 1) }
        // Placed by layout(), as constraints inside the web view would change the web view's own size
        view.addSubview(bar)
        self.bar = bar
        layout()
        return bar
    }

    /// Keeps the bar at the bottom, also after turning the device
    func layout() {
        guard let bar, let view = bar.superview else { return }
        let height = bar.sizeThatFits(view.bounds.size).height
        bar.frame = CGRect(x: 0, y: view.bounds.height - height, width: view.bounds.width, height: height)
    }
}
