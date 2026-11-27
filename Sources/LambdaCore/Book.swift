import Foundation

public enum BookPart: String, CaseIterable, Hashable, Sendable {
    case foundations
    case algebraicStructures
    case sequencingAndEffects
    case evaluationAndTypes

    public var numeral: String {
        switch self {
        case .foundations: "I"
        case .algebraicStructures: "II"
        case .sequencingAndEffects: "III"
        case .evaluationAndTypes: "IV"
        }
    }

    public var title: String {
        switch self {
        case .foundations: "Foundations"
        case .algebraicStructures: "Algebraic Structures"
        case .sequencingAndEffects: "Sequencing & Effects"
        case .evaluationAndTypes: "Evaluation & Types"
        }
    }

    public var era: String {
        switch self {
        case .foundations: "1936–1978"
        case .algebraicStructures: "1950–2005"
        case .sequencingAndEffects: "1973–2026"
        case .evaluationAndTypes: "1940–2026"
        }
    }
}

public struct ChapterEntry: Identifiable, Hashable, Sendable {
    public let id: String
    public let number: Int?
    public let part: BookPart?
    public let title: String
    public let filename: String
    public let languages: [ProgrammingLanguage]

    public var isCompletable: Bool { part != nil }

    public init(
        id: String,
        number: Int?,
        part: BookPart?,
        title: String,
        filename: String,
        languages: [ProgrammingLanguage] = []
    ) {
        self.id = id
        self.number = number
        self.part = part
        self.title = title
        self.filename = filename
        self.languages = languages
    }
}

public struct Book: Sendable {
    public let chapters: [ChapterEntry]

    public init(chapters: [ChapterEntry]) {
        self.chapters = chapters
    }

    public var completableIDs: [String] {
        chapters.filter(\.isCompletable).map(\.id)
    }

    public func chapter(id: String) -> ChapterEntry? {
        chapters.first { $0.id == id }
    }

    public func chapter(after id: String) -> ChapterEntry? {
        guard let idx = chapters.firstIndex(where: { $0.id == id }), idx + 1 < chapters.count else {
            return nil
        }
        return chapters[idx + 1]
    }

    public func chapter(before id: String) -> ChapterEntry? {
        guard let idx = chapters.firstIndex(where: { $0.id == id }), idx > 0 else {
            return nil
        }
        return chapters[idx - 1]
    }

    public func progressPosition(of id: String) -> (index: Int, total: Int)? {
        let ids = completableIDs
        guard let idx = ids.firstIndex(of: id) else { return nil }
        return (idx + 1, ids.count)
    }

    public static let lambdaBook = Book(chapters: [
        ChapterEntry(
            id: "welcome",
            number: nil,
            part: nil,
            title: "Preface",
            filename: "welcome.md",
            languages: [.scheme, .racket, .elixir, .scala]
        ),
        // Part I — Foundations
        ChapterEntry(
            id: "lambda-calculus",
            number: 1,
            part: .foundations,
            title: "The Lambda Calculus",
            filename: "01-lambda-calculus.md",
            languages: [.scheme, .racket]
        ),
        ChapterEntry(
            id: "s-functions",
            number: 2,
            part: .foundations,
            title: "S-Expressions & S-Functions",
            filename: "02-s-functions.md",
            languages: [.scheme, .racket]
        ),
        ChapterEntry(
            id: "closures-and-tco",
            number: 3,
            part: .foundations,
            title: "Closures, Scope & Tail Calls",
            filename: "03-closures-and-tco.md",
            languages: [.scheme, .racket, .elixir]
        ),
        // Part II — Algebraic Structures
        ChapterEntry(
            id: "adts-and-matching",
            number: 4,
            part: .algebraicStructures,
            title: "Algebraic Data & Pattern Matching",
            filename: "04-adts-and-matching.md",
            languages: [.scala, .elixir]
        ),
        ChapterEntry(
            id: "monoids",
            number: 5,
            part: .algebraicStructures,
            title: "Semigroups & Monoids",
            filename: "05-monoids.md",
            languages: [.scala, .elixir]
        ),
        ChapterEntry(
            id: "functors-applicatives",
            number: 6,
            part: .algebraicStructures,
            title: "Functors & Applicatives",
            filename: "06-functors-applicatives.md",
            languages: [.scala, .elixir]
        ),
        // Part III — Sequencing & Effects
        ChapterEntry(
            id: "monads",
            number: 7,
            part: .sequencingAndEffects,
            title: "Monads: Programmable Semicolons",
            filename: "07-monads.md",
            languages: [.scala, .elixir]
        ),
        ChapterEntry(
            id: "effect-systems",
            number: 8,
            part: .sequencingAndEffects,
            title: "Algebraic Effects & Handlers",
            filename: "08-effect-systems.md",
            languages: [.racket, .scala]
        ),
        ChapterEntry(
            id: "actors-and-beam",
            number: 9,
            part: .sequencingAndEffects,
            title: "Processes as Effects",
            filename: "09-actors-and-beam.md",
            languages: [.elixir]
        ),
        // Part IV — Evaluation & Types
        ChapterEntry(
            id: "streams-and-laziness",
            number: 10,
            part: .evaluationAndTypes,
            title: "Laziness, Streams & Codata",
            filename: "10-streams-and-laziness.md",
            languages: [.racket, .elixir, .scala]
        ),
        ChapterEntry(
            id: "type-systems",
            number: 11,
            part: .evaluationAndTypes,
            title: "Types, Polymorphism & Proofs",
            filename: "11-type-systems.md",
            languages: [.scala]
        ),
    ])
}
