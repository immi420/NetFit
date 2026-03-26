import Cocoa
import ServiceManagement

class AppDelegate: NSObject, NSApplicationDelegate {

    var statusItem: NSStatusItem!
    var timer: Timer?

    var lastReceived: UInt64 = 0
    var lastSent: UInt64 = 0

    // MARK: - Settings
    enum SpeedMode {
        case downloadOnly, uploadOnly, both
    }

    enum UnitMode {
        case kb, mb
    }

    var speedMode: SpeedMode = .both
    var unitMode: UnitMode = .kb

    func applicationDidFinishLaunching(_ notification: Notification) {

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.title = "Starting..."

        setupMenu()

        enableAutoLaunch()

        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { _ in
            self.updateSpeed()
        }
    }

    // MARK: - Menu

    func setupMenu() {
        let menu = NSMenu()

        // Speed Mode
        let speedMenu = NSMenu()
        speedMenu.addItem(NSMenuItem(title: "Download Only", action: #selector(setDownloadOnly), keyEquivalent: ""))
        speedMenu.addItem(NSMenuItem(title: "Upload Only", action: #selector(setUploadOnly), keyEquivalent: ""))
        speedMenu.addItem(NSMenuItem(title: "Both", action: #selector(setBoth), keyEquivalent: ""))

        let speedItem = NSMenuItem(title: "Show", action: nil, keyEquivalent: "")
        menu.setSubmenu(speedMenu, for: speedItem)
        menu.addItem(speedItem)

        // Unit Mode
        let unitMenu = NSMenu()
        unitMenu.addItem(NSMenuItem(title: "KB/s", action: #selector(setKB), keyEquivalent: ""))
        unitMenu.addItem(NSMenuItem(title: "MB/s", action: #selector(setMB), keyEquivalent: ""))

        let unitItem = NSMenuItem(title: "Units", action: nil, keyEquivalent: "")
        menu.setSubmenu(unitMenu, for: unitItem)
        menu.addItem(unitItem)

        menu.addItem(NSMenuItem.separator())

        menu.addItem(NSMenuItem(title: "Quit", action: #selector(quit), keyEquivalent: "q"))

        statusItem.menu = menu
    }

    // MARK: - Actions

    @objc func setDownloadOnly() { speedMode = .downloadOnly }
    @objc func setUploadOnly() { speedMode = .uploadOnly }
    @objc func setBoth() { speedMode = .both }

    @objc func setKB() { unitMode = .kb }
    @objc func setMB() { unitMode = .mb }

    @objc func quit() {
        NSApp.terminate(nil)
    }

    // MARK: - Speed Logic

    func updateSpeed() {
        let (received, sent) = getNetworkBytes()

        var download = Double(received - lastReceived) / 1024.0
        var upload = Double(sent - lastSent) / 1024.0

        lastReceived = received
        lastSent = sent

        if unitMode == .mb {
            download /= 1024
            upload /= 1024
        }

        let unit = unitMode == .kb ? "KB/s" : "MB/s"

        var text = ""

        switch speedMode {
        case .downloadOnly:
            text = "↓ \(format(download)) \(unit)"
        case .uploadOnly:
            text = "↑ \(format(upload)) \(unit)"
        case .both:
            text = "↓ \(format(download)) ↑ \(format(upload))"
        }

        DispatchQueue.main.async {
            self.statusItem.button?.title = text
            if let button = self.statusItem.button {
                let color = NSColor.white

                let attributes: [NSAttributedString.Key: Any] = [
                    .foregroundColor: color,
                    .font: NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium)
                ]

                button.attributedTitle = NSAttributedString(string: text, attributes: attributes)
            }
        }
    }

    func format(_ value: Double) -> String {
        return String(format: "%.1f", value)
    }

    // MARK: - Color Logic

    func colorForSpeed(download: Double, upload: Double) -> NSColor {
        let maxSpeed = max(download, upload)

        switch maxSpeed {
        case 0..<50:
            return NSColor.systemGray
        case 50..<500:
            return NSColor.systemGreen
        case 500..<2000:
            return NSColor.systemOrange
        default:
            return NSColor.systemRed
        }
    }

    // MARK: - Network

    func getNetworkBytes() -> (UInt64, UInt64) {
        var addrs: UnsafeMutablePointer<ifaddrs>?
        var totalReceived: UInt64 = 0
        var totalSent: UInt64 = 0

        if getifaddrs(&addrs) == 0 {
            var pointer = addrs

            while pointer != nil {
                let interface = pointer!.pointee
                let name = String(cString: interface.ifa_name)
                let addrFamily = interface.ifa_addr.pointee.sa_family

                if addrFamily == UInt8(AF_LINK) && (name == "en0" || name == "en1") {
                    let data = unsafeBitCast(interface.ifa_data, to: UnsafeMutablePointer<if_data>.self)

                    totalSent += UInt64(data.pointee.ifi_obytes)
                    totalReceived += UInt64(data.pointee.ifi_ibytes)
                }

                pointer = interface.ifa_next
            }

            freeifaddrs(addrs)
        }

        return (totalReceived, totalSent)
    }

    // MARK: - Auto Launch

    func enableAutoLaunch() {
        do {
            try SMAppService.mainApp.register()
        } catch {
            print("Auto-launch failed: \(error)")
        }
    }
}
