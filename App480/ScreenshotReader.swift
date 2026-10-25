import UIKit
import Vision

/// Textigenkänning direkt på telefonen (Vision). Inget skickas till nätet.
enum ScreenshotReader {
    static func recognize(_ image: UIImage) async -> [String] {
        guard let cg = image.cgImage else { return [] }
        return await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let request = VNRecognizeTextRequest()
                request.recognitionLevel = .accurate
                request.recognitionLanguages = ["sv-SE", "en-US"]
                request.usesLanguageCorrection = true
                try? VNImageRequestHandler(cgImage: cg, options: [:]).perform([request])
                let observations = request.results ?? []
                // Uppifrån och ned (Vision har origo nere till vänster)
                let sorted = observations.sorted { $0.boundingBox.minY > $1.boundingBox.minY }
                continuation.resume(returning: sorted.compactMap { $0.topCandidates(1).first?.string })
            }
        }
    }
}

struct ParsedFK {
    var remainingSjuk = 0
    var remainingLagsta = 0
    var doubleTaken = 0
    var foundSjuk = false
    var foundLagsta = false
    var foundDouble = false
    var allFound: Bool { foundSjuk && foundLagsta && foundDouble }
}

/// Tolkar texten från FK:s Mina sidor. Letar efter nyckelord och tar första
/// heltalet (0–480) på samma rad eller raden under.
/// FK kan ändra sin layout – därför får användaren alltid bekräfta siffrorna.
enum FKParser {
    static func parse(_ lines: [String]) -> ParsedFK {
        var r = ParsedFK()
        for (i, line) in lines.enumerated() {
            let l = line.lowercased()
            var candidates = [line]
            if i + 1 < lines.count { candidates.append(lines[i + 1]) }
            guard let n = candidates.lazy.compactMap(firstNumber).first else { continue }

            if l.contains("sjukpenning") && !r.foundSjuk {
                r.remainingSjuk = n
                r.foundSjuk = true
            } else if (l.contains("lägsta") || l.contains("lagsta")) && !r.foundLagsta {
                r.remainingLagsta = n
                r.foundLagsta = true
            } else if l.contains("dubbel") && !r.foundDouble {
                r.doubleTaken = n
                r.foundDouble = true
            }
        }
        return r
    }

    static func firstNumber(_ s: String) -> Int? {
        for match in s.matches(of: #/\b\d{1,3}\b/#) {
            if let n = Int(match.output), n <= Rules.totalDays { return n }
        }
        return nil
    }
}
