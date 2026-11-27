import Foundation

public enum ProgrammingLanguage: String, CaseIterable, Codable, Identifiable, Hashable, Sendable {
    case scheme
    case racket
    case elixir
    case scala

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .scheme: "Scheme"
        case .racket: "Racket"
        case .elixir: "Elixir"
        case .scala: "Scala 3"
        }
    }

    public var shortLabel: String {
        switch self {
        case .scheme: "SCM"
        case .racket: "RKT"
        case .elixir: "EX"
        case .scala: "SCALA"
        }
    }

    public var fileExtension: String {
        switch self {
        case .scheme: "scm"
        case .racket: "rkt"
        case .elixir: "exs"
        case .scala: "sc"
        }
    }

    public var defaultSnippet: String {
        switch self {
        case .scheme:
            """
            ;; Church numerals in Scheme (instant built-in evaluator)
            (define zero  (lambda (f) (lambda (x) x)))
            (define (succ n) (lambda (f) (lambda (x) (f ((n f) x)))))
            (define three (succ (succ (succ zero))))
            ((three (lambda (n) (+ n 1))) 0)
            """
        case .racket:
            """
            #lang racket
            ;; Delimited continuations in Racket
            (require racket/control)
            (+ 1 (reset (* 2 (shift k (k (k 5))))))
            """
        case .elixir:
            """
            # Pipes, pattern matching, and processes in Elixir
            1..10
            |> Enum.filter(&(rem(&1, 2) == 0))
            |> Enum.map(&(&1 * &1))
            |> Enum.sum()
            |> IO.inspect(label: "sum of even squares")
            """
        case .scala:
            """
            // Monoids with Scala 3 given/using
            trait Monoid[A]:
              def empty: A
              def combine(x: A, y: A): A

            given Monoid[Int] with
              def empty = 0
              def combine(x: Int, y: Int) = x + y

            def foldAll[A](xs: List[A])(using m: Monoid[A]): A =
              xs.foldLeft(m.empty)(m.combine)

            println(foldAll(List(1, 2, 3, 4, 5)))
            """
        }
    }
}

public struct Exercise: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public let chapterID: String
    public let title: String
    public let language: ProgrammingLanguage
    public let prompt: String
    public let starterCode: String
    public let testHarness: String
    public let expectedOutput: String
    public let hint: String
    public let solution: String

    public init(
        id: String,
        chapterID: String,
        title: String,
        language: ProgrammingLanguage,
        prompt: String,
        starterCode: String,
        testHarness: String,
        expectedOutput: String,
        hint: String,
        solution: String
    ) {
        self.id = id
        self.chapterID = chapterID
        self.title = title
        self.language = language
        self.prompt = prompt
        self.starterCode = starterCode
        self.testHarness = testHarness
        self.expectedOutput = expectedOutput
        self.hint = hint
        self.solution = solution
    }
}

public struct ExecutionResult: Equatable, Sendable {
    public let stdout: String
    public let stderr: String
    public let value: String?
    public let exitCode: Int32
    public let durationMs: Int

    public var succeeded: Bool { exitCode == 0 }

    public var combinedOutput: String {
        var parts: [String] = []
        if !stdout.isEmpty { parts.append(stdout.trimmingCharacters(in: .newlines)) }
        if let value, !value.isEmpty { parts.append("=> \(value)") }
        if !stderr.isEmpty { parts.append(stderr.trimmingCharacters(in: .newlines)) }
        return parts.joined(separator: "\n")
    }
}

public struct ExerciseCheckResult: Equatable, Sendable {
    public let passed: Bool
    public let execution: ExecutionResult
    public let message: String
}
