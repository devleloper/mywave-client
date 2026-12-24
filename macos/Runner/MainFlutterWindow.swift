import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let targetSize = NSSize(width: 1360, height: 860)
    let visibleFrame = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
    let initialWidth = min(targetSize.width, visibleFrame.width - 48)
    let initialHeight = min(targetSize.height, visibleFrame.height - 48)
    let windowFrame = NSRect(
      x: visibleFrame.midX - initialWidth / 2,
      y: visibleFrame.midY - initialHeight / 2,
      width: initialWidth,
      height: initialHeight
    )

    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)
    self.minSize = NSSize(width: 420, height: 680)

    // Frameless native macOS chrome: hide standard grey titlebar, extend Flutter
    // full-bleed into the title area, keep rounded corners and smooth dragging.
    self.styleMask.insert(.fullSizeContentView)
    self.titlebarAppearsTransparent = true
    self.titleVisibility = .hidden
    self.isMovableByWindowBackground = true
    self.isOpaque = false
    self.backgroundColor = NSColor(calibratedRed: 0.063, green: 0.071, blue: 0.078, alpha: 1.0)
    self.hasShadow = true

    if #available(macOS 11.0, *) {
      self.toolbarStyle = .unifiedCompact
    }

    if let contentView = self.contentView {
      contentView.wantsLayer = true
      contentView.layer?.cornerRadius = 16
      contentView.layer?.masksToBounds = true
    }

    RegisterGeneratedPlugins(registry: flutterViewController)

    super.awakeFromNib()
  }
}
