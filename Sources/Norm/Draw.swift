import AppKit
import NormCore

private let steps = 6
private let stepHeight: CGFloat = 2
private let stepGap: CGFloat = 1
private let columnWidth: CGFloat = 3
private let columnGap: CGFloat = 1
private let clusterGap: CGFloat = 3

private var efficiencyColor: NSColor { .systemTeal }
private var performanceColor: NSColor { .systemBlue }
// Colors that come from the system follow the menu bar: light or dark.
private var offColor: NSColor { .labelColor.withAlphaComponent(0.18) }

func renderCPU(
    _ load: CPULoad?, efficiencyCores: Int, busyness: Busyness = .normal, height: CGFloat
) -> NSImage {
    let litSteps = cpuSteps(load)
    let efficiency = efficiencyCores < litSteps.count ? efficiencyCores : 0
    let xs = columnXs(litSteps.count, efficiency: efficiency)
    let width = xs.last.map { $0 + columnWidth } ?? 0
    return NSImage(size: NSSize(width: width, height: height), flipped: false) { _ in
        let columnHeight = CGFloat(steps) * (stepHeight + stepGap) - stepGap
        let bottom = ((height - columnHeight) / 2).rounded()
        for (index, lit) in litSteps.enumerated() {
            let base = index < efficiency ? efficiencyColor : performanceColor
            for step in 0..<steps {
                (step < lit ? busyness.color(normal: stepColor(step, base)) : offColor).setFill()
                NSRect(
                    x: xs[index], y: bottom + CGFloat(step) * (stepHeight + stepGap),
                    width: columnWidth, height: stepHeight
                ).fill(using: .sourceOver)
            }
        }
        return true
    }
}

/// The icon is drawn again only when one of these numbers changes.
func cpuSteps(_ load: CPULoad?) -> [Int] {
    let cores = load?.cores ?? Array(repeating: 0, count: ProcessInfo.processInfo.processorCount)
    return cores.map { Int((min(max($0, 0), 1) * Double(steps)).rounded()) }
}

private func stepColor(_ step: Int, _ base: NSColor) -> NSColor {
    switch step {
    case steps - 1: .systemRed
    case steps - 2: .systemOrange
    default: base
    }
}

private func columnXs(_ count: Int, efficiency: Int) -> [CGFloat] {
    var xs: [CGFloat] = []
    var x: CGFloat = 0
    for index in 0..<count {
        if index == efficiency && index > 0 { x += clusterGap - columnGap }
        xs.append(x)
        x += columnWidth + columnGap
    }
    return xs
}
