import AppKit
import SwiftMath

/// Renders LaTeX equations via SwiftMath into cached template NSImages that adapt to light/dark ink.
@MainActor
final class MathRenderer {
    struct Rendered {
        let image: NSImage
        let size: CGSize
        let baselineOffset: CGFloat
    }

    private var cache: [String: Rendered] = [:]

    func render(latex: String, display: Bool, fontSize: CGFloat) -> Rendered? {
        let key = "\(display ? "D" : "I")|\(Int(fontSize.rounded()))|\(latex)"
        if let hit = cache[key] { return hit }

        let normalized = Self.normalize(latex)
        let math = MTMathImage(
            latex: normalized,
            fontSize: fontSize,
            textColor: .black,
            labelMode: display ? .display : .text,
            textAlignment: .left
        )
        let (error, image) = math.asImage()
        guard let image, error == nil, image.size.width > 0, image.size.height > 0 else {
            return nil
        }
        image.isTemplate = true
        let rendered = Rendered(
            image: image,
            size: image.size,
            baselineOffset: -(image.size.height * 0.20)
        )
        cache[key] = rendered
        return rendered
    }

    /// Normalize standard LaTeX macros for SwiftMath compatibility.
    static func normalize(_ latex: String) -> String {
        latex
            .replacingOccurrences(of: #"\operatorname{"#, with: #"\mathrm{"#)
            .replacingOccurrences(of: #"\text{"#, with: #"\mathrm{"#)
            .replacingOccurrences(of: #"\texttt{"#, with: #"\mathrm{"#)
            .replacingOccurrences(of: #"\dots"#, with: #"\ldots"#)
            .replacingOccurrences(of: #"\mathbin{>=>}"#, with: #"\mathbin{\ge\!\!\!>}"#)
            .replacingOccurrences(of: #"\mathbin{?\Rightarrow}"#, with: #"\;?\!\Rightarrow\;"#)
            .replacingOccurrences(of: #"\longmapsto"#, with: #"\mapsto"#)
            .replacingOccurrences(of: #"\longrightarrow"#, with: #"\rightarrow"#)
            .replacingOccurrences(of: #"\implies"#, with: #"\Rightarrow"#)
    }
}
