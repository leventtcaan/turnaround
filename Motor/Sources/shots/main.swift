import AppKit
import TurnaroundUI

// swift run shots DIR [shop] [en|tr] [--dark] [--large] [--only NAME]
var a = Array(CommandLine.arguments.dropFirst())
let dark = a.contains("--dark"), large = a.contains("--large")
a.removeAll { $0 == "--dark" || $0 == "--large" }
var only: String?
if let i = a.firstIndex(of: "--only") { only = a[i + 1]; a.removeSubrange(i...(i + 1)) }
NSApplication.shared.setActivationPolicy(.prohibited)
Gallery.run(to: URL(fileURLWithPath: a[0]), shop: a.count > 1 ? a[1] : "pizza", language: a.count > 2 ? a[2] : "en", dark: dark, large: large, only: only)
