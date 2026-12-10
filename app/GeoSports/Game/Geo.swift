//  Geo.swift — Equal Earth projection, great-circle distance and scoring.
//  The app's scoring is display-only: the server computes the real score in submit_guess.

import CoreGraphics
import CoreLocation
import UIKit

// MARK: - Equal Earth projection (Šavrič, Patterson & Jenny 2018). Same constants as d3-geo.

enum EqualEarth {
    private static let A1 = 1.340264, A2 = -0.081106, A3 = 0.000893, A4 = 0.003796
    private static let M = sqrt(3.0) / 2

    /// Unit projection: lon/lat in degrees → x in about −2.7…2.7, y in about −1.3…1.3 (y up).
    static func project(_ c: CLLocationCoordinate2D) -> CGPoint {
        let l = c.longitude * .pi / 180
        let t = asin(M * sin(c.latitude * .pi / 180)), t2 = t * t, t6 = t2 * t2 * t2
        let x = l * cos(t) / (M * (A1 + 3 * A2 * t2 + t6 * (7 * A3 + 9 * A4 * t2)))
        let y = t * (A1 + A2 * t2 + t6 * (A3 + A4 * t2))
        return CGPoint(x: x, y: y)
    }

    /// Inverse of `project`. Returns nil outside the world outline.
    static func invert(_ p: CGPoint) -> CLLocationCoordinate2D? {
        let y = Double(p.y)
        var t = y
        for _ in 0..<12 {
            let t2 = t * t, t6 = t2 * t2 * t2
            let f = t * (A1 + A2 * t2 + t6 * (A3 + A4 * t2)) - y
            let fp = A1 + 3 * A2 * t2 + t6 * (7 * A3 + 9 * A4 * t2)
            t -= f / fp
        }
        let s = sin(t) / M
        guard abs(s) <= 1 else { return nil }
        let t2 = t * t, t6 = t2 * t2 * t2
        let lon = Double(p.x) * M * (A1 + 3 * A2 * t2 + t6 * (7 * A3 + 9 * A4 * t2)) / cos(t)
        guard abs(lon) <= .pi else { return nil }
        return CLLocationCoordinate2D(latitude: asin(s) * 180 / .pi, longitude: lon * 180 / .pi)
    }
}

// MARK: - Distance and scoring

enum Scoring {
    static let earthRadiusKm = 6371.0

    static func distanceKm(_ a: CLLocationCoordinate2D, _ b: CLLocationCoordinate2D) -> Double {
        let r = Double.pi / 180
        let dLat = (b.latitude - a.latitude) * r, dLon = (b.longitude - a.longitude) * r
        let h = pow(sin(dLat / 2), 2) + cos(a.latitude * r) * cos(b.latitude * r) * pow(sin(dLon / 2), 2)
        return 2 * earthRadiusKm * asin(min(1, sqrt(h)))
    }

    /// Shown distance: max(0, d − radius). Score: 1000 inside the radius, else 1000·e^(−shown/2000).
    static func result(guess: CLLocationCoordinate2D, answer: CLLocationCoordinate2D, radiusKm: Double) -> (shownKm: Int, score: Int) {
        let d = distanceKm(guess, answer)
        let shown = max(0, d - radiusKm)
        let score = d <= radiusKm ? 1000 : Int((1000 * exp(-shown / 2000)).rounded())
        return (Int(shown.rounded()), score)
    }
}

