import Foundation

func t(_ zh:String,_ en:String) -> String { en }

@main struct Check {
    static func main() throws {
        let base = URL(fileURLWithPath:"build/MenuLite-1.0.0-Universal.zip")
        let file = try Data(contentsOf:base)
        let sig = try Data(contentsOf:base.appendingPathExtension("sig"))
        let temp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at:temp,withIntermediateDirectories:false)
        defer { try? FileManager.default.removeItem(at:temp) }
        var bad = file
        bad[0] ^= 1
        do {
            try Updater.verify(bad,sig)
            fatalError("tampered archive accepted")
        } catch {}
        let bundle = try Updater.unpack(file,signature:sig,version:"1.0.0",into:temp)
        precondition(bundle.lastPathComponent == "MenuLite.app")
        print("Tamper rejection and verified bundle extraction passed")
    }
}
