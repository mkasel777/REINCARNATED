// Starts the game. On the very first start the Mac spends about a minute preparing the graphics
// before the game can show anything, so a small window says so. Later starts go straight in.
import AppKit
let me = Bundle.main.executableURL!, args = CommandLine.arguments
let cache = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("game.reincarnated.godot")
let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "0"
let ready = cache.appendingPathComponent("ready-" + build).path

if args.count == 3 && args[1] == "--getting-ready" {
  let game = pid_t(args[2]) ?? 0, app = NSApplication.shared
  app.setActivationPolicy(.accessory)
  let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 440, height: 150), styleMask: [.borderless], backing: .buffered, defer: false)
  w.level = .floating; w.backgroundColor = NSColor(red: 0.07, green: 0.043, blue: 0.10, alpha: 1); w.center()
  func say(_ s: String, _ size: CGFloat, _ y: CGFloat, _ c: NSColor) {
    let l = NSTextField(labelWithString: s); l.font = NSFont(name: "Georgia", size: size); l.textColor = c; l.alignment = .center
    l.frame = NSRect(x: 0, y: y, width: 440, height: size * 1.6); w.contentView!.addSubview(l)
  }
  say("REINCARNATED", 24, 92, NSColor(red: 1, green: 0.84, blue: 0.48, alpha: 1))
  say("Getting ready. This takes about a minute, only this once.", 13, 60, .white)
  let bar = NSProgressIndicator(frame: NSRect(x: 60, y: 28, width: 320, height: 12)); bar.isIndeterminate = true; bar.startAnimation(nil)
  w.contentView!.addSubview(bar); w.orderFrontRegardless()
  let began = Date()
  Timer.scheduledTimer(withTimeInterval: 0.3, repeats: true) { _ in
    if FileManager.default.fileExists(atPath: ready) || kill(game, 0) != 0 || Date().timeIntervalSince(began) > 300 { exit(0) }
  }
  app.run()
}

if !FileManager.default.fileExists(atPath: ready) {
  let p = Process(); p.executableURL = me; p.arguments = ["--getting-ready", String(getpid())]
  try? p.run()
  setenv("REINCARNATED_READY", ready, 1)
}
let engine = me.deletingLastPathComponent().appendingPathComponent("Game").path
var argv: [UnsafeMutablePointer<CChar>?] = ([engine] + args.dropFirst()).map { strdup($0) }; argv.append(nil)
execv(engine, &argv)
