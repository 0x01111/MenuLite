import AppKit
import CryptoKit

enum UpdateFailure: LocalizedError {
    case invalid, missing, install
    var errorDescription: String? {
        switch self {
        case .invalid: return t("更新验证失败，已取消。","Update verification failed.")
        case .missing: return t("GitHub 暂无可用发布。","No GitHub release available.")
        case .install: return t("无法替换应用，请手动安装。","Could not replace the app. Install manually.")
        }
    }
}

struct Release: Decodable { let tag_name: String }

enum Updater {
    static let repository = "0x01111/MenuLite"
    static let publicKey = "vEbzapkSjcbZ3WqMxLTW+o/C6PWG2CzyCdYU8c7ZPyg="
    static var installed: String { Bundle.main.object(forInfoDictionaryKey:"CFBundleShortVersionString") as? String ?? "1.0.0" }

    static func fetch(_ url: URL) async throws -> Data {
        let (data,response) = try await URLSession.shared.data(from:url)
        guard let http = response as? HTTPURLResponse else { throw UpdateFailure.invalid }
        if http.statusCode == 404 { throw UpdateFailure.missing }
        guard http.statusCode == 200, http.url?.scheme == "https" else { throw UpdateFailure.invalid }
        return data
    }

    static func latest() async throws -> String {
        let url = URL(string:"https://api.github.com/repos/\(repository)/releases/latest")!
        let release = try JSONDecoder().decode(Release.self,from:try await fetch(url))
        guard release.tag_name.hasPrefix("v") else { throw UpdateFailure.invalid }
        return String(release.tag_name.dropFirst())
    }

    static func verify(_ data:Data,_ signature:Data) throws {
        guard let key = Data(base64Encoded:publicKey),
              try Curve25519.Signing.PublicKey(rawRepresentation:key).isValidSignature(signature,for:data)
              else { throw UpdateFailure.invalid }
    }

    static func unpack(_ data:Data,signature:Data,version:String,into folder:URL) throws -> URL {
        try verify(data,signature)
        let file = folder.appendingPathComponent("download.zip")
        try data.write(to:file,options:.withoutOverwriting)
        let tool = Process()
        tool.executableURL = URL(fileURLWithPath:"/usr/bin/ditto")
        tool.arguments = ["-x","-k",file.path,folder.path]
        try tool.run()
        tool.waitUntilExit()
        let app = folder.appendingPathComponent("MenuLite.app")
        guard tool.terminationStatus == 0, let bundle = Bundle(url:app),
              bundle.bundleIdentifier == "io.github.0x01111.MenuLite",
              bundle.object(forInfoDictionaryKey:"CFBundleShortVersionString") as? String == version,
              let executable = bundle.executablePath, FileManager.default.isExecutableFile(atPath:executable)
              else { throw UpdateFailure.invalid }
        return app
    }

    static func install(_ version:String) async throws {
        guard newer(version,than:installed) else { throw UpdateFailure.invalid }
        let base = "https://github.com/\(repository)/releases/download/v\(version)/MenuLite-\(version)-Universal.zip"
        let signature = try await fetch(URL(string:base+".sig")!)
        let archive = try await fetch(URL(string:base)!)
        let current = Bundle.main.bundleURL
        let fm = FileManager.default
        let temp = try fm.url(for:.itemReplacementDirectory,in:.userDomainMask,appropriateFor:current,create:true)
        defer { try? fm.removeItem(at:temp) }
        let candidate = try unpack(archive,signature:signature,version:version,into:temp)
        // An atomic exchange leaves the installed app untouched if the operation fails.
        guard renamex_np(candidate.path,current.path,UInt32(RENAME_SWAP)) == 0 else { throw UpdateFailure.install }
        do {
            let config = NSWorkspace.OpenConfiguration()
            config.createsNewApplicationInstance = true
            config.arguments = ["--replacing-running-version"]
            _ = try await NSWorkspace.shared.openApplication(at:current,configuration:config)
        } catch {
            _ = renamex_np(candidate.path,current.path,UInt32(RENAME_SWAP))
            throw error
        }
    }
}
