import AppKit
import KeyOpenCore
import SwiftUI

@MainActor
final class MenuBarPopover: NSObject, NSPopoverDelegate {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let popover = NSPopover()
    private let tracker: FrontmostTracker
    private let library: LibraryAccess
    private let viewModel = ScanViewModel()
    private var idealContentSize = CGSize.zero

    init(tracker: FrontmostTracker, actions: AppActions) {
        self.tracker = tracker
        self.library = actions.library
        super.init()

        let resize: (CGSize) -> Void = { [weak self] size in self?.contentResized(to: size) }
        let content = MenuContentView(viewModel: viewModel)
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
        popover.delegate = self
        // Keep the popover frame and its contents in step when a section folds.
        popover.animates = false
        if #available(macOS 14, *) {
            popover.hasFullSizeContent = true
        }
        popover.contentViewController = hosting
        idealContentSize = hosting.sizeThatFits(in: .zero)
        popover.contentSize = idealContentSize

        // Match MenuBarExtra: a Command-drag off the menu bar quits KeyOpen.
        statusItem.behavior = .terminationOnRemoval
        statusItem.button?.image = NSImage(systemSymbolName: "keyboard", accessibilityDescription: "KeyOpen")
        statusItem.button?.target = self
        statusItem.button?.action = #selector(toggle)
    }

    func hide() {
        popover.close()
    }

    func popoverWillShow(_ notification: Notification) {
        viewModel.scan(target: tracker.lastActiveApp, store: library.store)
    }

    func popoverDidShow(_ notification: Notification) {
        fitToSafeArea()
    }

    @objc private func toggle() {
        guard let button = statusItem.button, button.window != nil else { return }
        if popover.isShown {
            hide()
        } else {
            show(relativeTo: button)
        }
    }

    private func show(relativeTo anchor: NSView) {
        popover.show(relativeTo: anchor.bounds, of: anchor, preferredEdge: .minY)
        guard let window = popover.contentViewController?.view.window else { return }
        NSApp.activate(ignoringOtherApps: true)
        window.makeKey()
        // Start keyboard navigation at the window, as the hotkey panel does.
        DispatchQueue.main.async { [weak window] in window?.makeFirstResponder(nil) }
    }

    private func contentResized(to size: CGSize) {
        guard size.width > 0, size.height > 0, size != idealContentSize else { return }
        idealContentSize = size
        // Read the safe area after AppKit completes the current layout pass.
        DispatchQueue.main.async { [weak self] in self?.fitToSafeArea() }
    }

    private func fitToSafeArea(recheck: Bool = true) {
        guard popover.isShown, let host = popover.contentViewController?.view, host.window != nil else { return }
        let size = PanelLayout.popoverSize(
            fitting: idealContentSize, current: popover.contentSize, safeArea: host.safeAreaRect.size)
        guard popover.contentSize != size else { return }
        popover.contentSize = size
        // AppKit can reapply its native perimeter on resize. Measure again once
        // after that layout pass so the resulting safe area stays tight.
        if recheck {
            DispatchQueue.main.async { [weak self] in self?.fitToSafeArea(recheck: false) }
        }
    }
}
