import CryptoKit
import Foundation
import Darwin

// Run --init once on the release machine. Never store the private key in the repository.
let folder = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".menulite-signing")
let file = folder.appendingPathComponent("release.key")
let args = CommandLine.arguments
guard args.count == 2 else { exit(2) }
if args[1] == "--init" && !FileManager.default.fileExists(atPath:file.path) {
    umask(0o077)
    try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
    try Curve25519.Signing.PrivateKey().rawRepresentation.write(to:file,options:.withoutOverwriting)
}
let key = try Curve25519.Signing.PrivateKey(rawRepresentation:Data(contentsOf:file))
let publicKey = key.publicKey.rawRepresentation.base64EncodedString()
if args[1] == "--init" {
    print(publicKey)
} else {
    let source = try String(contentsOfFile:"Sources/Updater.swift")
    guard source.contains(publicKey) else { exit(3) }
    let zip = URL(fileURLWithPath:args[1])
    let data = try Data(contentsOf:zip)
    let signature = try key.signature(for:data)
    guard key.publicKey.isValidSignature(signature,for:data) else { exit(4) }
    try signature.write(to:zip.appendingPathExtension("sig"))
}
