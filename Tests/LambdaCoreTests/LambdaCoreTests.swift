import Foundation
import Testing
@testable import LambdaCore

@Suite("Gwerndown Parser")
struct GwerndownParserTests {
    @Test func parsesFrontmatterAndGwernBlocks() {
        let md = """
        ---
        title: Test Chapter
        tags: lambda, monoids
        era: 1936--1960
        languages: Scheme, Scala 3
        ---

        ::: epigraph
        Functions all the way down.
        — Alonzo Church
        :::

        ::: abstract
        A concise summary with $x + y = z$.
        :::

        Opening paragraph with a footnote[^1].

        ## First Section

        $$(\\lambda x.\\, x)\\; y \\longrightarrow_\\beta y$$

        ::: collapse "Derivation"
        Hidden proof step.
        :::

        ::: exercise church-numerals :::

        ---

        [^1]: Footnote body text.
        """

        let doc = GwerndownParser.parse(md)
        #expect(doc.frontmatter.title == "Test Chapter")
        #expect(doc.frontmatter.tags == ["lambda", "monoids"])
        #expect(doc.frontmatter.era == "1936–1960")
        #expect(doc.headings.count == 1)
        #expect(doc.headings[0].title == "First Section")
        #expect(doc.exerciseIDs == ["church-numerals"])
        #expect(doc.footnotes.count == 1)
        #expect(doc.footnotes[0].number == 1)
    }
}

@Suite("Scheme Evaluator")
struct SchemeEvaluatorTests {
    @Test func churchNumeralsAndZCombinator() throws {
        let eval = SchemeEvaluator()
        let code = """
        (define Z
          (lambda (f)
            ((lambda (x) (f (lambda (v) ((x x) v))))
             (lambda (x) (f (lambda (v) ((x x) v)))))))
        (define fact
          (Z (lambda (self)
               (lambda (n) (if (= n 0) 1 (* n (self (- n 1))))))))
        (fact 6)
        """
        let (val, _) = try eval.evalProgram(code)
        #expect(val == .number(720))
    }

    @Test func tailCallOptimizationHandlesDeepRecursion() throws {
        let eval = SchemeEvaluator()
        let code = """
        (define (sum-to n)
          (define (loop k acc)
            (if (= k 0) acc (loop (- k 1) (+ acc k))))
          (loop n 0))
        (sum-to 5000)
        """
        let (val, _) = try eval.evalProgram(code)
        #expect(val == .number(12_502_500))
    }

    @Test func sFunctionsAndMetaCircularMiniEval() throws {
        let eval = SchemeEvaluator()
        let code = """
        (define (lookup key env)
          (cond ((null? env) '())
                ((eq? (car (car env)) key) (cdr (car env)))
                (else (lookup key (cdr env)))))
        (define env (list (cons 'a '(1 2 3))))
        (car (lookup 'a env))
        """
        let (val, _) = try eval.evalProgram(code)
        #expect(val == .number(1))
    }
}

@Suite("Book & Exercises Integrity")
struct BookIntegrityTests {
    @Test func allChaptersAndReferencedExercisesExist() throws {
        let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        let chaptersDir = root.appendingPathComponent("Content/chapters")
        let exercisesURL = root.appendingPathComponent("Content/exercises/exercises.json")

        let data = try Data(contentsOf: exercisesURL)
        let exercises = try JSONDecoder().decode([Exercise].self, from: data)
        let exerciseMap = Dictionary(uniqueKeysWithValues: exercises.map { ($0.id, $0) })

        for ch in Book.lambdaBook.chapters {
            let fileURL = chaptersDir.appendingPathComponent(ch.filename)
            let source = try String(contentsOf: fileURL, encoding: .utf8)
            // Ensure no Haskell sneaked into the book
            #expect(!source.lowercased().contains("haskell"), "Chapter \(ch.id) should not reference Haskell")
            let doc = GwerndownParser.parse(source)
            for exID in doc.exerciseIDs {
                #expect(exerciseMap[exID] != nil, "Exercise \(exID) referenced in \(ch.id) must exist in exercises.json")
            }
        }
    }

    @Test func allSchemeExerciseSolutionsPass() async throws {
        let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        let exercisesURL = root.appendingPathComponent("Content/exercises/exercises.json")
        let data = try Data(contentsOf: exercisesURL)
        let exercises = try JSONDecoder().decode([Exercise].self, from: data)
        let runner = LanguageRunner()

        for ex in exercises where ex.language == .scheme {
            let result = await runner.check(exercise: ex, userCode: ex.solution)
            #expect(result.passed, "Scheme exercise \(ex.id) failed: \(result.message)")
        }
    }
}

@Suite("Workspace & Autocomplete")
struct WorkspaceAndCompletionTests {
    @Test func multiFileWorkspacePerLanguageRootAndRun() async throws {
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("lb-test-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: tmp) }

        let ws = WorkspaceManager(baseURL: tmp)
        let scmFiles = ws.listFiles(for: .scheme)
        let scalaFiles = ws.listFiles(for: .scala)
        #expect(scmFiles.count >= 2)
        #expect(scalaFiles.count >= 2)
        #expect(ws.rootURL(for: .scheme) != ws.rootURL(for: .scala))

        // Multi-file Scheme project uses helpers.scm from main.scm
        let runner = LanguageRunner()
        let res = await runner.runProject(rootURL: ws.rootURL(for: .scheme), activeFile: "main.scm", language: .scheme)
        #expect(res.succeeded)
        #expect(res.value == "12")
    }

    @Test func syntaxHighlighterTerminatesForAllSeedWorkspaces() {
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("lb-hl-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: tmp) }
        let ws = WorkspaceManager(baseURL: tmp)

        for lang in ProgrammingLanguage.allCases {
            for file in ws.listFiles(for: lang) {
                let src = ws.readFile(name: file.name, language: lang)
                let tokens = SyntaxHighlighter.tokenize(src, language: lang.rawValue)
                let joined = tokens.map(\.text).joined()
                #expect(joined == src, "Tokenization round-trip failed for \(lang.rawValue)/\(file.name)")
            }
        }
    }

    @Test func autocompleteFindsWorkspaceSymbolsAndKeywords() {
        let items = CodeCompletion.suggest(
            prefix: "chu",
            language: .scheme,
            workspaceSources: ["(define (church-add m n) m)\n(define (church-mult m n) n)"]
        )
        #expect(items.contains { $0.label == "church-add" })
        #expect(items.contains { $0.label == "church-mult" })
    }
}
