import Foundation

public struct WorkspaceFile: Identifiable, Hashable, Sendable {
    public var id: String { name }
    public let name: String
    public let url: URL

    public init(name: String, url: URL) {
        self.name = name
        self.url = url
    }
}

/// Manages per-language multi-file project roots on disk:
/// `~/Library/Application Support/LambdaBook/Workspaces/<language>/`
public final class WorkspaceManager: @unchecked Sendable {
    public let baseURL: URL

    public init(baseURL: URL? = nil) {
        if let baseURL {
            self.baseURL = baseURL
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
            self.baseURL = appSupport.appendingPathComponent("LambdaBook/Workspaces", isDirectory: true)
        }
    }

    public func rootURL(for language: ProgrammingLanguage) -> URL {
        let dir = baseURL.appendingPathComponent(language.rawValue, isDirectory: true)
        ensureSeeded(dir: dir, language: language)
        return dir
    }

    public func listFiles(for language: ProgrammingLanguage) -> [WorkspaceFile] {
        let dir = rootURL(for: language)
        guard let urls = try? FileManager.default.contentsOfDirectory(
            at: dir,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles]
        ) else { return [] }

        return urls
            .filter { (try? $0.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true }
            .map { WorkspaceFile(name: $0.lastPathComponent, url: $0) }
            .sorted { a, b in
                let aMain = a.name.lowercased().hasPrefix("main.")
                let bMain = b.name.lowercased().hasPrefix("main.")
                if aMain != bMain { return aMain }
                return a.name.localizedStandardCompare(b.name) == .orderedAscending
            }
    }

    public func readFile(name: String, language: ProgrammingLanguage) -> String {
        let url = rootURL(for: language).appendingPathComponent(name)
        return (try? String(contentsOf: url, encoding: .utf8)) ?? ""
    }

    public func writeFile(name: String, content: String, language: ProgrammingLanguage) {
        let url = rootURL(for: language).appendingPathComponent(name)
        try? content.write(to: url, atomically: true, encoding: .utf8)
    }

    public func createFile(name rawName: String, language: ProgrammingLanguage, initialContent: String? = nil) -> WorkspaceFile? {
        var name = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "/", with: "")
        guard !name.isEmpty else { return nil }
        if !name.contains(".") {
            let ext = language == .scala ? "scala" : language.fileExtension
            name += ".\(ext)"
        }
        let url = rootURL(for: language).appendingPathComponent(name)
        if !FileManager.default.fileExists(atPath: url.path) {
            let content = initialContent ?? Self.starterTemplate(filename: name, language: language)
            try? content.write(to: url, atomically: true, encoding: .utf8)
        }
        return WorkspaceFile(name: name, url: url)
    }

    public func deleteFile(name: String, language: ProgrammingLanguage) {
        let url = rootURL(for: language).appendingPathComponent(name)
        try? FileManager.default.removeItem(at: url)
    }

    public func resetWorkspace(for language: ProgrammingLanguage) {
        let dir = baseURL.appendingPathComponent(language.rawValue, isDirectory: true)
        try? FileManager.default.removeItem(at: dir)
        ensureSeeded(dir: dir, language: language)
    }

    private func ensureSeeded(dir: URL, language: ProgrammingLanguage) {
        let fm = FileManager.default
        let exists = fm.fileExists(atPath: dir.path)
        if !exists {
            try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        let existing = (try? fm.contentsOfDirectory(atPath: dir.path))?.filter { !$0.hasPrefix(".") } ?? []
        guard existing.isEmpty else { return }

        for (filename, body) in Self.seedFiles(for: language) {
            let fileURL = dir.appendingPathComponent(filename)
            try? body.write(to: fileURL, atomically: true, encoding: .utf8)
        }
    }

    private static func starterTemplate(filename: String, language: ProgrammingLanguage) -> String {
        switch language {
        case .scheme:
            return ";; \(filename)\n\n"
        case .racket:
            return "#lang racket\n;; \(filename)\n(provide (all-defined-out))\n\n"
        case .elixir:
            let modName = filename.split(separator: ".").first.map { String($0).capitalized } ?? "Helper"
            return "defmodule \(modName) do\n  \nend\n"
        case .scala:
            return "// \(filename)\n\n"
        }
    }

    private static func seedFiles(for language: ProgrammingLanguage) -> [(String, String)] {
        switch language {
        case .scheme:
            return [
                ("main.scm", """
                ;; Multi-file Scheme workspace (helpers.scm is loaded automatically)
                (define three (succ (succ (succ zero))))
                (define four  (succ three))

                (displayln (list 'three (to-int three)))
                (displayln (list 'sum   (to-int (church-add three four))))
                (to-int (church-mult three four))
                """),
                ("helpers.scm", """
                ;; Church numerals shared across the Scheme project
                (define zero (lambda (f) (lambda (x) x)))
                (define (succ n) (lambda (f) (lambda (x) (f ((n f) x)))))
                (define (church-add m n) (lambda (f) (lambda (x) ((m f) ((n f) x)))))
                (define (church-mult m n) (lambda (f) (m (n f))))
                (define (to-int n) ((n (lambda (x) (+ x 1))) 0))
                """),
            ]
        case .racket:
            return [
                ("main.rkt", """
                #lang racket
                (require "effects.rkt")

                ;; Find all pairs (x, y) from {1,2,3} whose sum is 4
                (displayln
                  (run-amb (lambda ()
                    (define x (amb '(1 2 3)))
                    (define y (amb '(1 2 3)))
                    (if (= (+ x y) 4)
                        (list x y)
                        (amb '())))))
                """),
                ("effects.rkt", """
                #lang racket
                (require racket/control)
                (provide amb run-amb)

                (define (amb xs)
                  (shift k (append-map k xs)))

                (define (run-amb thunk)
                  (reset (list (thunk))))
                """),
            ]
        case .elixir:
            return [
                ("main.exs", """
                # Multi-file Elixir workspace (other .exs files are loaded before main.exs)
                stats =
                  [10, 20, 30, 40]
                  |> Monoid.fold_map({0, 0}, fn {c1, s1}, {c2, s2} -> {c1 + c2, s1 + s2} end, &{1, &1})

                IO.inspect(stats, label: "{count, sum}")
                """),
                ("monoid.exs", """
                defmodule Monoid do
                  def fold_map(enum, empty, combine, f) do
                    Enum.reduce(enum, empty, fn x, acc -> combine.(acc, f.(x)) end)
                  end
                end
                """),
            ]
        case .scala:
            return [
                ("Main.scala", """
                // Multi-file Scala 3 workspace (Monoid.scala is compiled alongside Main.scala)
                @main def run(): Unit =
                  val total = foldMap(List(1, 2, 3, 4, 5))(identity)
                  println(s"sum = $total")
                """),
                ("Monoid.scala", """
                trait Monoid[A]:
                  def empty: A
                  def combine(x: A, y: A): A

                given Monoid[Int] with
                  def empty = 0
                  def combine(x: Int, y: Int) = x + y

                def foldMap[A, B](xs: List[A])(f: A => B)(using m: Monoid[B]): B =
                  xs.foldLeft(m.empty)((acc, a) => m.combine(acc, f(a)))
                """),
            ]
        }
    }
}
