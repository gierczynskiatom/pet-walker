import AppKit
import Darwin

setbuf(stdout, nil)

let application = NSApplication.shared
let appDelegate = AppDelegate()
application.setActivationPolicy(.accessory)
application.delegate = appDelegate
application.run()
