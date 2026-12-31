import Foundation

enum LanguageSetting: String, CaseIterable {
    case system = "system"
    case english = "en"
    case simplifiedChinese = "zh-Hans"
}

enum ResolvedLanguage: Equatable {
    case english
    case simplifiedChinese

    static func resolve(
        _ setting: LanguageSetting,
        preferredLanguages: [String] = Locale.preferredLanguages
    ) -> ResolvedLanguage {
        switch setting {
        case .english:
            return .english
        case .simplifiedChinese:
            return .simplifiedChinese
        case .system:
            if let primary = preferredLanguages.first?.lowercased(), primary.hasPrefix("zh") {
                return .simplifiedChinese
            }
            return .english
        }
    }
}

struct LocalizedText: Decodable, Equatable {
    let en: String
    let zhCN: String

    enum CodingKeys: String, CodingKey {
        case en
        case zhCN = "zh-CN"
    }

    func text(for language: ResolvedLanguage) -> String {
        switch language {
        case .english: return en
        case .simplifiedChinese: return zhCN
        }
    }
}

struct Step: Decodable, Equatable {
    let seconds: Int
    let title: LocalizedText
    let instruction: LocalizedText
}

struct Routine: Decodable, Equatable {
    let id: String
    let title: LocalizedText
    let steps: [Step]

    var duration: Int {
        steps.reduce(0) { $0 + $1.seconds }
    }

    func stepIndex(at elapsed: Int) -> Int? {
        guard elapsed >= 0, elapsed < duration else { return nil }
        var end = 0
        for (index, step) in steps.enumerated() {
            end += step.seconds
            if elapsed < end { return index }
        }
        return nil
    }

    func stepEnd(at index: Int) -> Int {
        steps.prefix(index + 1).reduce(0) { $0 + $1.seconds }
    }
}

struct ReferenceLink: Decodable, Equatable {
    let name: LocalizedText
    let url: String
}

struct Plan: Decodable, Equatable {
    let routines: [Routine]
    let references: [ReferenceLink]
}

func formatClock(_ seconds: Int) -> String {
    let clamped = max(0, seconds)
    return String(format: "%02d:%02d", clamped / 60, clamped % 60)
}
