// The "How Norm Works" window. The code of the menu bar draws its icons, from made-up readings.

import AppKit
import NormCore
import SwiftUI

struct HelpView: View {
    let close: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            section("In the menu bar") {
                Grid(alignment: .leading, horizontalSpacing: 24, verticalSpacing: 5) {
                    GridRow {
                        Text("")
                        Text("Normal")
                        Text("Busier than usual")
                        Text("Much busier")
                    }
                    .foregroundStyle(.secondary)
                    icons(
                        "CPU", [.normal, .busy, .veryBusy].map(ExampleIcon.cpu),
                        """
                        One column for each core: first the efficiency cores (teal), then the performance \
                        cores (blue). A core that works hard also has an orange and a red step at its top.
                        """)
                    icons(
                        "GPU", [.normal, .busy, .veryBusy].map(ExampleIcon.gpu),
                        "The last 30 seconds. The dashed line is your usual level.")
                    icons(
                        "Memory", [.normal, .warning, .critical].map(ExampleIcon.memory),
                        """
                        The free memory in GB. Orange: macOS works hard to make room. Red: your Mac can get \
                        slow.
                        """)
                }
            }
            section("Your usual level") {
                Text(
                    """
                    Norm learns what is normal for you: in 9 of 10 minutes, your CPU or GPU is below this level. \
                    It uses the last 168 hours with the screen on, about a month of work. In the first hour, it \
                    guesses 20%.
                    """)
                Text(
                    """
                    The colors start above your usual level. When it is 20%, an icon is orange from 40% and red from \
                    80%.
                    """)
            }
            section("In the menus") {
                Text(
                    """
                    The numbers, the colors and the apps of the CPU and the GPU are the average of the last 30 \
                    seconds, so a short peak changes nothing.
                    """)
                Text(
                    """
                    100% is the whole CPU, so all apps add up to the number at the top. In Activity Monitor, \
                    100% is one core.
                    """)
                Text("An app counts with all programs that run in it. The small line shows the largest ones.")
            }
            section("Good to know") {
                Text("Hold Command and drag an icon to move it.")
                Text("Norm saves only the average load of each minute, on this Mac.")
                if !AppInfo.isDev {
                    Text("Norm connects to the internet only when you choose \"Check for Updates…\".")
                }
            }
            DialogButtons(choices: [("OK", close)])
        }
        .font(.system(size: 13))
        .padding(24)
        .frame(width: 520, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func section(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(title).font(.system(size: 15, weight: .semibold))
            content()
        }
    }

    @ViewBuilder
    private func icons(_ name: String, _ pictures: [NSImage], _ text: String) -> some View {
        GridRow {
            Text(name).fontWeight(.semibold)
            ForEach(pictures.indices, id: \.self) { Image(nsImage: pictures[$0]) }
        }
        GridRow {
            Text("")
            Text(text).gridCellColumns(3).padding(.bottom, 6)
        }
    }
}

/// The icons in their three colors. The README shows them too.
enum ExampleIcon {
    private static let height: CGFloat = 22  // the height the menu bar gives an icon

    static func cpu(_ busyness: Busyness) -> NSImage {
        switch busyness {
        case .normal: cpu([0.5, 0.35, 0.2, 0.2, 1, 0.35, 0.2, 0.2])
        case .busy: cpu([0.7, 0.85, 0.5, 0.7], .busy)
        case .veryBusy: cpu([1, 0.85, 1, 1], .veryBusy)
        }
    }

    /// `loads` repeats until each core of this Mac has one.
    static func cpu(_ loads: [Double], _ busyness: Busyness = .normal) -> NSImage {
        let cores = (0..<ProcessInfo.processInfo.processorCount).map { loads[$0 % loads.count] }
        return renderCPU(
            CPULoad(user: 0, system: 0, cores: cores), efficiencyCores: CPUSampler().efficiencyCores,
            busyness: busyness, height: height)
    }

    /// Busy for the last seconds, and before that normal.
    static func gpu(_ busyness: Busyness) -> NSImage {
        let (seconds, load) =
            switch busyness {
            case .normal: (0, 0.0)
            case .busy: (22, 0.6)
            case .veryBusy: (27, 0.95)
            }
        let normal = (0..<31 - seconds).map { $0 % 11 == 3 ? 0.4 : 0.07 + 0.03 * sin(Double($0)) }
        let busy = (0..<seconds).map { load + 0.04 * sin(Double($0)) }
        return renderGPU(normal + busy, usual: 0.2, busyness: busyness, height: height)
    }

    static func memory(_ pressure: MemoryPressure) -> NSImage {
        let free =
            switch pressure {
            case .normal: 6.3
            case .warning: 0.8
            case .critical: 0.3
            }
        return renderMemoryNumber(
            MemoryStats(
                total: 24, apps: 0, compressed: 0, system: 0, gpu: 0, hardware: 0, cached: free, unused: 0,
                pressure: pressure, swappedNow: 0, swapUsed: 0), height: height)
    }
}
