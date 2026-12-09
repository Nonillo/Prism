import Foundation

enum FuzzyMatch {
    private static func fold(_ s: String) -> String {
        s.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
    }

    /// Puntuación de coincidencia: nil si no coincide. Mayor = mejor.
    static func score(_ query: String, in text: String) -> Int? {
        let q = fold(query.trimmingCharacters(in: .whitespaces))
        guard !q.isEmpty else { return 0 }
        let t = fold(text)
        if let range = t.range(of: q) {
            let offset = t.distance(from: t.startIndex, to: range.lowerBound)
            return 1000 - min(offset, 500)
        }
        // Todas las palabras presentes
        let words = q.split(separator: " ")
        if words.count > 1, words.allSatisfy({ t.contains($0) }) { return 400 }
        // Subsecuencia (difusa)
        var score = 0, streak = 0
        var idx = t.startIndex
        for ch in q where ch != " " {
            guard let found = t[idx...].firstIndex(of: ch) else { return nil }
            streak = found == idx ? streak + 1 : 0
            score += 1 + streak * 2
            idx = t.index(after: found)
        }
        return min(score, 300)
    }
}
