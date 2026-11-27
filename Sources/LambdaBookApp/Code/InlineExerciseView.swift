import LambdaCore
import SwiftUI

/// Interleaved programming exercise rendered directly inside a chapter's reading flow.
/// Monochrome Gwern/Tiro aesthetic—no loud icon boxes.
struct InlineExerciseView: View {
    let exercise: Exercise
    @Bindable var model: AppModel

    @State private var code: String = ""
    @State private var expanded: Bool = true
    @State private var showHint: Bool = false
    @State private var isRunning: Bool = false
    @State private var runResult: ExecutionResult?
    @State private var checkResult: ExerciseCheckResult?
    @Environment(\.textScale) private var scale

    private var isPassed: Bool {
        model.passedExercises.contains(exercise.id) || (checkResult?.passed == true)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header

            if expanded {
                Rectangle().fill(Ink.border).frame(height: 1)

                VStack(alignment: .leading, spacing: 12) {
                    Text(GwerndownParser.smartTypography(exercise.prompt))
                        .font(Ink.serif(15 * scale))
                        .foregroundStyle(Ink.secondary)
                        .lineSpacing(4)
                        .fixedSize(horizontal: false, vertical: true)

                    // Editor box
                    CodeEditor(
                        text: Binding(
                            get: { code },
                            set: {
                                code = $0
                                model.setDraft($0, for: exercise.id)
                            }
                        ),
                        fontSize: 12.5 * scale,
                        onRun: { runCheck() }
                    )
                    .frame(height: editorHeight)
                    .background(Ink.page)
                    .overlay(Rectangle().strokeBorder(Ink.border, lineWidth: 1))

                    // Action bar
                    HStack(spacing: 8) {
                        InkButton(title: isRunning ? "Running…" : "Check", disabled: isRunning) {
                            runCheck()
                        }
                        QuietButton(title: "Run", disabled: isRunning) {
                            runOnly()
                        }
                        QuietButton(title: showHint ? "Hide Hint" : "Hint") {
                            withAnimation(.easeOut(duration: 0.14)) { showHint.toggle() }
                        }
                        GhostTextButton(label: "Solution") {
                            code = exercise.solution
                            model.setDraft(code, for: exercise.id)
                        }
                        GhostTextButton(label: "Reset") {
                            code = exercise.starterCode
                            model.setDraft(code, for: exercise.id)
                            checkResult = nil
                            runResult = nil
                        }
                        Spacer()
                        GhostTextButton(label: "Open in REPL") {
                            model.openInRepl(code: code, language: exercise.language)
                        }
                    }

                    if showHint {
                        Text("Hint: \(exercise.hint)")
                            .font(Ink.sans(12.5))
                            .foregroundStyle(Ink.secondary)
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Ink.shadeDeep.opacity(0.6))
                    }

                    outputArea
                }
                .padding(16)
            }
        }
        .background(Ink.shade)
        .overlay(Rectangle().strokeBorder(isPassed ? Ink.pass.opacity(0.45) : Ink.border, lineWidth: 1))
        .onAppear {
            if code.isEmpty {
                code = model.draft(for: exercise)
            }
        }
    }

    private var header: some View {
        Button {
            withAnimation(.easeOut(duration: 0.16)) { expanded.toggle() }
        } label: {
            HStack(spacing: 10) {
                Text("EXERCISE")
                    .font(Ink.mono(10, weight: .semibold))
                    .tracking(1.2)
                    .foregroundStyle(Ink.faint)

                Text(exercise.language.displayName)
                    .font(Ink.mono(10.5, weight: .medium))
                    .foregroundStyle(Ink.secondary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Ink.fill)

                Text(exercise.title)
                    .font(Ink.sans(13.5 * scale, weight: .semibold))
                    .foregroundStyle(Ink.primary)
                    .lineLimit(1)

                Spacer()

                if isPassed {
                    Text("PASSED")
                        .font(Ink.mono(10, weight: .semibold))
                        .tracking(1.0)
                        .foregroundStyle(Ink.pass)
                }

                Text(expanded ? "−" : "+")
                    .font(Ink.mono(13))
                    .foregroundStyle(Ink.faint)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 11)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var outputArea: some View {
        if let check = checkResult {
            VStack(alignment: .leading, spacing: 6) {
                Text(check.passed ? "✓ \(check.message)" : "✗ \(check.message)")
                    .font(Ink.mono(12, weight: .medium))
                    .foregroundStyle(check.passed ? Ink.pass : Ink.fail)
                    .textSelection(.enabled)

                if !check.execution.stderr.isEmpty {
                    Text(check.execution.stderr.trimmingCharacters(in: .whitespacesAndNewlines))
                        .font(Ink.mono(11.5))
                        .foregroundStyle(Ink.fail)
                        .textSelection(.enabled)
                }
            }
            .padding(11)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Ink.page)
            .overlay(Rectangle().strokeBorder(check.passed ? Ink.pass.opacity(0.4) : Ink.fail.opacity(0.4), lineWidth: 1))
        } else if let res = runResult {
            VStack(alignment: .leading, spacing: 4) {
                Text("OUTPUT (\(res.durationMs) ms)")
                    .font(Ink.mono(10, weight: .semibold))
                    .foregroundStyle(Ink.faint)
                Text(res.combinedOutput.isEmpty ? "(no output)" : res.combinedOutput)
                    .font(Ink.mono(12))
                    .foregroundStyle(res.succeeded ? Ink.primary : Ink.fail)
                    .textSelection(.enabled)
            }
            .padding(11)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Ink.page)
            .overlay(Rectangle().strokeBorder(Ink.border, lineWidth: 1))
        }
    }

    private var editorHeight: CGFloat {
        let lines = max(5, min(18, code.components(separatedBy: "\n").count + 1))
        return CGFloat(lines) * (17 * scale) + 18
    }

    private func runOnly() {
        isRunning = true
        checkResult = nil
        let currentCode = code
        Task {
            let res = await model.runner.run(code: currentCode, language: exercise.language, statefulScheme: false)
            runResult = res
            isRunning = false
        }
    }

    private func runCheck() {
        isRunning = true
        runResult = nil
        let currentCode = code
        Task {
            let res = await model.runner.check(exercise: exercise, userCode: currentCode)
            checkResult = res
            if res.passed {
                model.markExercisePassed(exercise.id)
            }
            isRunning = false
        }
    }
}
