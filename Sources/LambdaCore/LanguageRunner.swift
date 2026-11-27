import Foundation

/// Runs code in Scheme (in-process), Racket, Elixir, and Scala 3.
public actor LanguageRunner {
    private let schemeEvaluator = SchemeEvaluator()
    private static let searchPaths = [
        "/opt/homebrew/bin",
        "/usr/local/bin",
        "/usr/bin",
        "/bin",
        NSHomeDirectory() + "/.local/bin",
        NSHomeDirectory() + "/.sdkman/candidates/scala/current/bin",
    ]

    public init() {}

    public func resetScheme() {
        schemeEvaluator.reset()
    }

    public nonisolated static func executablePath(for language: ProgrammingLanguage) -> String? {
        switch language {
        case .scheme:
            return "built-in"
        case .racket:
            return findBinary("racket")
        case .elixir:
            return findBinary("elixir")
        case .scala:
            return findBinary("scala") ?? findBinary("scala-cli")
        }
    }

    private static func findBinary(_ name: String) -> String? {
        for dir in searchPaths {
            let full = (dir as NSString).appendingPathComponent(name)
            if FileManager.default.isExecutableFile(atPath: full) {
                return full
            }
        }
        return nil
    }

    public func run(code: String, language: ProgrammingLanguage, statefulScheme: Bool = false) async -> ExecutionResult {
        let start = Date()
        switch language {
        case .scheme:
            let eval = statefulScheme ? schemeEvaluator : SchemeEvaluator()
            do {
                let (val, out) = try eval.evalProgram(code)
                let ms = Int(Date().timeIntervalSince(start) * 1000)
                let valStr = val == .void ? nil : val.description
                return ExecutionResult(stdout: out, stderr: "", value: valStr, exitCode: 0, durationMs: ms)
            } catch {
                let ms = Int(Date().timeIntervalSince(start) * 1000)
                return ExecutionResult(stdout: "", stderr: "\(error)", value: nil, exitCode: 1, durationMs: ms)
            }

        case .racket:
            guard let bin = Self.executablePath(for: .racket) else {
                return missingBinaryResult("racket", hint: "Install Racket via `brew install --cask racket` or `brew install minimal-racket`.")
            }
            let prepared = code.trimmingCharacters(in: .whitespacesAndNewlines).hasPrefix("#lang")
                ? code
                : "#lang racket\n" + code
            return await runProcess(executable: bin, args: ["{FILE}"], code: prepared, ext: "rkt", start: start)

        case .elixir:
            guard let bin = Self.executablePath(for: .elixir) else {
                return missingBinaryResult("elixir", hint: "Install Elixir via `brew install elixir`.")
            }
            return await runProcess(executable: bin, args: ["{FILE}"], code: code, ext: "exs", start: start)

        case .scala:
            guard let bin = Self.executablePath(for: .scala) else {
                return missingBinaryResult("scala", hint: "Install Scala 3 via `brew install scala`.")
            }
            return await runProcess(executable: bin, args: ["run", "{FILE}"], code: code, ext: "sc", start: start)
        }
    }

    public func runProject(
        rootURL: URL,
        activeFile: String,
        language: ProgrammingLanguage
    ) async -> ExecutionResult {
        let start = Date()
        let fm = FileManager.default
        let allFiles = (try? fm.contentsOfDirectory(at: rootURL, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])) ?? []

        switch language {
        case .scheme:
            let eval = SchemeEvaluator()
            let scmFiles = allFiles
                .filter { $0.pathExtension == "scm" || $0.pathExtension == "ss" }
                .sorted { $0.lastPathComponent < $1.lastPathComponent }
            let helpers = scmFiles.filter { $0.lastPathComponent != activeFile }
            let activeURL = rootURL.appendingPathComponent(activeFile)

            do {
                var stdoutAcc = ""
                for helper in helpers {
                    let src = try String(contentsOf: helper, encoding: .utf8)
                    let (_, out) = try eval.evalProgram(src)
                    stdoutAcc += out
                }
                let mainSrc = try String(contentsOf: activeURL, encoding: .utf8)
                let (val, out) = try eval.evalProgram(mainSrc)
                stdoutAcc += out
                let ms = Int(Date().timeIntervalSince(start) * 1000)
                let valStr = val == .void ? nil : val.description
                return ExecutionResult(stdout: stdoutAcc, stderr: "", value: valStr, exitCode: 0, durationMs: ms)
            } catch {
                let ms = Int(Date().timeIntervalSince(start) * 1000)
                return ExecutionResult(stdout: "", stderr: "\(error)", value: nil, exitCode: 1, durationMs: ms)
            }

        case .racket:
            guard let bin = Self.executablePath(for: .racket) else {
                return missingBinaryResult("racket", hint: "Install Racket via `brew install --cask racket`.")
            }
            let target = rootURL.appendingPathComponent(activeFile).path
            return await runProcessInDir(executable: bin, args: [target], cwd: rootURL, start: start)

        case .elixir:
            guard let bin = Self.executablePath(for: .elixir) else {
                return missingBinaryResult("elixir", hint: "Install Elixir via `brew install elixir`.")
            }
            let helpers = allFiles
                .filter { ($0.pathExtension == "exs" || $0.pathExtension == "ex") && $0.lastPathComponent != activeFile }
                .sorted { $0.lastPathComponent < $1.lastPathComponent }
            var args: [String] = []
            for h in helpers {
                args.append("-r")
                args.append(h.path)
            }
            args.append(rootURL.appendingPathComponent(activeFile).path)
            return await runProcessInDir(executable: bin, args: args, cwd: rootURL, start: start)

        case .scala:
            guard let bin = Self.executablePath(for: .scala) else {
                return missingBinaryResult("scala", hint: "Install Scala 3 via `brew install scala`.")
            }
            let scalaFiles = allFiles
                .filter { $0.pathExtension == "scala" || $0.pathExtension == "sc" }
                .sorted { $0.lastPathComponent < $1.lastPathComponent }
                .map(\.path)
            guard !scalaFiles.isEmpty else {
                return ExecutionResult(stdout: "", stderr: "No .scala or .sc files in project root.", value: nil, exitCode: 1, durationMs: 0)
            }
            return await runProcessInDir(executable: bin, args: ["run"] + scalaFiles, cwd: rootURL, start: start)
        }
    }

    private func runProcessInDir(
        executable: String,
        args: [String],
        cwd: URL,
        start: Date
    ) async -> ExecutionResult {
        await withCheckedContinuation { continuation in
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: executable)
            proc.arguments = args
            proc.currentDirectoryURL = cwd
            var env = ProcessInfo.processInfo.environment
            let existingPath = env["PATH"] ?? "/usr/bin:/bin"
            env["PATH"] = (Self.searchPaths + [existingPath]).joined(separator: ":")
            proc.environment = env

            let outPipe = Pipe()
            let errPipe = Pipe()
            proc.standardOutput = outPipe
            proc.standardError = errPipe

            let timeoutTask = Task {
                try? await Task.sleep(for: .seconds(25))
                if !Task.isCancelled && proc.isRunning {
                    proc.terminate()
                }
            }

            proc.terminationHandler = { p in
                timeoutTask.cancel()
                let outData = outPipe.fileHandleForReading.readDataToEndOfFile()
                let errData = errPipe.fileHandleForReading.readDataToEndOfFile()
                let stdout = String(data: outData, encoding: .utf8) ?? ""
                let stderr = String(data: errData, encoding: .utf8) ?? ""
                let ms = Int(Date().timeIntervalSince(start) * 1000)
                continuation.resume(returning: ExecutionResult(
                    stdout: stdout,
                    stderr: stderr,
                    value: nil,
                    exitCode: p.terminationStatus,
                    durationMs: ms
                ))
            }

            do {
                try proc.run()
            } catch {
                timeoutTask.cancel()
                let ms = Int(Date().timeIntervalSince(start) * 1000)
                continuation.resume(returning: ExecutionResult(
                    stdout: "",
                    stderr: "Launch failed: \(error.localizedDescription)",
                    value: nil,
                    exitCode: 1,
                    durationMs: ms
                ))
            }
        }
    }

    public func check(exercise: Exercise, userCode: String) async -> ExerciseCheckResult {
        let combined: String
        if exercise.language == .racket {
            let strippedUser = stripLangHeader(userCode)
            let strippedHarness = stripLangHeader(exercise.testHarness)
            combined = "#lang racket\n" + strippedUser + "\n\n" + strippedHarness
        } else {
            combined = userCode + "\n\n" + exercise.testHarness
        }

        let result = await run(code: combined, language: exercise.language, statefulScheme: false)
        let actual = normalizeOutput(result.stdout.isEmpty ? (result.value ?? "") : result.stdout)
        let expected = normalizeOutput(exercise.expectedOutput)

        if result.succeeded && actual == expected {
            return ExerciseCheckResult(passed: true, execution: result, message: "All checks passed (\(result.durationMs) ms).")
        } else if !result.succeeded {
            return ExerciseCheckResult(passed: false, execution: result, message: "Execution failed.")
        } else {
            return ExerciseCheckResult(
                passed: false,
                execution: result,
                message: "Expected:\n\(expected)\n\nGot:\n\(actual.isEmpty ? "(no output)" : actual)"
            )
        }
    }

    private func stripLangHeader(_ code: String) -> String {
        let lines = code.components(separatedBy: "\n")
        return lines.filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("#lang ") }.joined(separator: "\n")
    }

    private func normalizeOutput(_ s: String) -> String {
        s.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "\r\n", with: "\n")
    }

    private func missingBinaryResult(_ name: String, hint: String) -> ExecutionResult {
        ExecutionResult(
            stdout: "",
            stderr: "Could not find `\(name)` in PATH. \(hint)",
            value: nil,
            exitCode: 127,
            durationMs: 0
        )
    }

    private func runProcess(
        executable: String,
        args: [String],
        code: String,
        ext: String,
        start: Date
    ) async -> ExecutionResult {
        let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent("lambdabook-\(UUID().uuidString)")
        do {
            try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)
        } catch {
            return ExecutionResult(stdout: "", stderr: "Temp dir error: \(error)", value: nil, exitCode: 1, durationMs: 0)
        }
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let fileURL = tmpDir.appendingPathComponent("snippet.\(ext)")
        do {
            try code.write(to: fileURL, atomically: true, encoding: .utf8)
        } catch {
            return ExecutionResult(stdout: "", stderr: "Write error: \(error)", value: nil, exitCode: 1, durationMs: 0)
        }

        let resolvedArgs = args.map { $0 == "{FILE}" ? fileURL.path : $0 }

        return await withCheckedContinuation { continuation in
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: executable)
            proc.arguments = resolvedArgs
            var env = ProcessInfo.processInfo.environment
            let existingPath = env["PATH"] ?? "/usr/bin:/bin"
            env["PATH"] = (Self.searchPaths + [existingPath]).joined(separator: ":")
            proc.environment = env

            let outPipe = Pipe()
            let errPipe = Pipe()
            proc.standardOutput = outPipe
            proc.standardError = errPipe

            let timeoutTask = Task {
                try? await Task.sleep(for: .seconds(25))
                if !Task.isCancelled && proc.isRunning {
                    proc.terminate()
                }
            }

            proc.terminationHandler = { p in
                timeoutTask.cancel()
                let outData = outPipe.fileHandleForReading.readDataToEndOfFile()
                let errData = errPipe.fileHandleForReading.readDataToEndOfFile()
                let stdout = String(data: outData, encoding: .utf8) ?? ""
                let stderr = String(data: errData, encoding: .utf8) ?? ""
                let ms = Int(Date().timeIntervalSince(start) * 1000)
                continuation.resume(returning: ExecutionResult(
                    stdout: stdout,
                    stderr: stderr,
                    value: nil,
                    exitCode: p.terminationStatus,
                    durationMs: ms
                ))
            }

            do {
                try proc.run()
            } catch {
                timeoutTask.cancel()
                let ms = Int(Date().timeIntervalSince(start) * 1000)
                continuation.resume(returning: ExecutionResult(
                    stdout: "",
                    stderr: "Launch failed: \(error.localizedDescription)",
                    value: nil,
                    exitCode: 1,
                    durationMs: ms
                ))
            }
        }
    }
}
