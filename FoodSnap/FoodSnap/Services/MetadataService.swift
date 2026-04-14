import Foundation
import UIKit
import CoreLocation
import ImageIO

/// Extracts EXIF metadata (GPS, timestamp, device) from a UIImage or raw Data.
struct MetadataService {

    struct ImageMetadata {
        var location: CLLocation?
        var captureDate: Date?
        var cameraModel: String?
        var pixelWidth: Int?
        var pixelHeight: Int?
    }

    // MARK: - Extract from Data (e.g., PHAsset or file)

    static func extract(from imageData: Data) -> ImageMetadata {
        var meta = ImageMetadata()
        guard let source = CGImageSourceCreateWithData(imageData as CFData, nil),
              let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [String: Any] else {
            return meta
        }

        // GPS
        if let gps = props[kCGImagePropertyGPSDictionary as String] as? [String: Any] {
            meta.location = extractLocation(from: gps)
        }

        // EXIF
        if let exif = props[kCGImagePropertyExifDictionary as String] as? [String: Any] {
            if let dateString = exif[kCGImagePropertyExifDateTimeOriginal as String] as? String {
                meta.captureDate = parseExifDate(dateString)
            }
        }

        // TIFF (camera model)
        if let tiff = props[kCGImagePropertyTIFFDictionary as String] as? [String: Any] {
            meta.cameraModel = tiff[kCGImagePropertyTIFFModel as String] as? String
        }

        // Dimensions
        meta.pixelWidth  = props[kCGImagePropertyPixelWidth as String] as? Int
        meta.pixelHeight = props[kCGImagePropertyPixelHeight as String] as? Int

        return meta
    }

    // MARK: - Helpers

    private static func extractLocation(from gps: [String: Any]) -> CLLocation? {
        guard
            let latVal  = gps[kCGImagePropertyGPSLatitude as String] as? Double,
            let latRef  = gps[kCGImagePropertyGPSLatitudeRef as String] as? String,
            let lonVal  = gps[kCGImagePropertyGPSLongitude as String] as? Double,
            let lonRef  = gps[kCGImagePropertyGPSLongitudeRef as String] as? String
        else { return nil }

        let lat = latRef == "S" ? -latVal : latVal
        let lon = lonRef == "W" ? -lonVal : lonVal
        let coord = CLLocationCoordinate2D(latitude: lat, longitude: lon)
        guard CLLocationCoordinate2DIsValid(coord) else { return nil }
        return CLLocation(latitude: lat, longitude: lon)
    }

    private static func parseExifDate(_ string: String) -> Date? {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy:MM:dd HH:mm:ss"
        return formatter.date(from: string)
    }
}
