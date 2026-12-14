import AppKit
import SwiftUI

@MainActor
final class MenuBarPopover: NSObject {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let popover = NSPopover()

    init(tracker: FrontmostTracker, actions: AppActions) {
        super.init()

        let resize: (CGSize) -> Void = { [weak popover] size in
            guard size != .zero, let popover, popover.contentSize != size else { return }
            popover.contentSize = size
        }
        let content = MenuContentView()
            .environmentObject(tracker)
            .environmentObject(actions)
            .environmentObject(actions.updates)
            .environmentObject(actions.library)
            // Measure the ideal size of the whole panel, including banners
            // and the footer, independently of the current popover size.
            .fixedSize()
            .background {
                GeometryReader { geometry in
                    Color.clear
                        .onAppear { resize(geometry.size) }
                        .onChange(of: geometry.size, perform: resize)
                }
            }
            .background {
                Color(nsColor: .windowBackgroundColor).ignoresSafeArea()
            }

        // The measured content drives the popover. Automatic hosting sizing
        // can count the popover's arrow insets as part of the content size.
        let hosting = NSHostingController(rootView: content)
        hosting.sizingOptions = []
        popover.behavior = .transient
        // Keep the popover frame and its contents in step when a section folds.
        popover.animates = false
        if #available(macOS 14, *) {
            popover.hasFullSizeContent = true
        }
        popover.contentViewController = hosting
        popover.contentSize = hosting.sizeThatFits(in: .zero)

        statusItem.behavior = .terminationOnRemoval
        statusItem.button?.image = NSImage(systemSymbolName: "keyboard", accessibilityDescription: "KeyOpen")
        statusItem.button?.target = self
        statusItem.button?.action = #selector(toggle)
    }

    func hide() {
        popover.close()
    }

    @objc private func toggle() {
        guard let button = statusItem.button, button.window != nil else { return }
        if popover.isShown {
            hide()
        } else {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        }
    }
}
