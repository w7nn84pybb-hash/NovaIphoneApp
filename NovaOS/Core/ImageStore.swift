import Foundation
import UIKit

enum ImageStore {
    static func imagesDir() -> URL {
        let base = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dir = base.appendingPathComponent("images", isDirectory: true)
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    static func saveJPEG(_ data: Data) -> String? {
        let file = UUID().uuidString + ".jpg"
        let url = imagesDir().appendingPathComponent(file)
        do {
            try data.write(to: url, options: [.atomic])
            return file
        } catch {
            print("Image save error: \(error)")
            return nil
        }
    }

    static func load(filename: String) -> UIImage? {
        let url = imagesDir().appendingPathComponent(filename)
        guard let d = try? Data(contentsOf: url) else { return nil }
        return UIImage(data: d)
    }
}
