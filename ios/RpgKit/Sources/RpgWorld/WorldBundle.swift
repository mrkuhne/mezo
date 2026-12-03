import Foundation
import Metal

/// Where the world's art and shader live: this module's own resource bundle (the spike read them from the app bundle).
enum WorldBundle {
    static func url(_ name: String, _ ext: String) -> URL? { Bundle.module.url(forResource: name, withExtension: ext, subdirectory: "Art") }
    static func path(_ name: String, _ ext: String) -> String? { url(name, ext)?.path }
    /// The shader, compiled by the Xcode build into the module's default library (the spike shipped `living.metallib`).
    @MainActor private static var cached: MTLLibrary?
    @MainActor static func library(_ device: MTLDevice) -> MTLLibrary? {
        if let cached { return cached }
        cached = try? device.makeDefaultLibrary(bundle: .module)
        return cached
    }
}
