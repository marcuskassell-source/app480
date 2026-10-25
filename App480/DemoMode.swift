import Foundation

/// Startargument för demo/skärmbilder:
///   -demo        visa exempeldata (sparas inte)
///   -tab N       starta på flik N (0–3)
///   -autoplay    bläddra automatiskt mellan flikarna
enum DemoMode {
    private static let args = ProcessInfo.processInfo.arguments
    static var isOn: Bool { args.contains("-demo") }
    static var autoplay: Bool { args.contains("-autoplay") }
    static var initialTab: Int {
        guard let i = args.firstIndex(of: "-tab"), i + 1 < args.count, let n = Int(args[i + 1]) else { return 0 }
        return n
    }
}
