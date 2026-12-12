import AppKit
import SwiftUI

// MARK: - Window drag support

struct WindowDragView: NSViewRepresentable {
    final class DragView: NSView {
        override var mouseDownCanMoveWindow: Bool { true }
    }

    func makeNSView(context: Context) -> NSView { DragView() }
    func updateNSView(_ nsView: NSView, context: Context) {}
}

// MARK: - Custom title bar

struct TitleBar: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        HStack(spacing: 10) {
            BrandMark()

            Text(L("app.name"))
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.ink)

            Text("v0.2")
                .font(Theme.mono)
                .foregroundStyle(Theme.ink3)

            Spacer(minLength: 12)

            Button {
                model.openOutputFolder()
            } label: {
                Label(L("titlebar.openOutput"), systemImage: "folder")
                    .labelStyle(.titleAndIcon)
            }
            .buttonStyle(GhostButtonStyle(tiny: true))
            .disabled(!model.engineReady && model.jobs.isEmpty)

            Button {
                model.showSettings = true
            } label: {
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 12, weight: .semibold))
            }
            .buttonStyle(RoundIconButtonStyle())
            .help(L("titlebar.settings"))
            .accessibilityLabel(L("titlebar.settings"))
        }
        .padding(.leading, Theme.bodySidePadding)
        .padding(.trailing, 16)
        .frame(height: Theme.titlebarHeight)
        .background(WindowDragView())
        .hairlineBottom()
    }
}

private struct BrandMark: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(Theme.ink)
            HStack(spacing: 2) {
                ForEach(0..<3, id: \.self) { index in
                    Capsule()
                        .fill(Theme.accent)
                        .frame(width: 2, height: [7, 12, 5][index])
                }
            }
        }
        .frame(width: 22, height: 22)
        .accessibilityHidden(true)
    }
}

// MARK: - Status bar

struct StatusBar: View {
    @Environment(AppModel.self) private var model

    private var dotColor: Color {
        switch model.status {
        case .ready: return Theme.green
        case .locating: return Theme.ink3
        case .failed: return Theme.accent
        }
    }

    private var engineLabel: String {
        switch model.status {
        case .ready: return L("status.ready")
        case .locating: return "…"
        case .failed: return L("status.engineMissing")
        }
    }

    var body: some View {
        HStack(spacing: 8) {
            StatusDot(color: dotColor)
            Text(model.engineVersion)
                .font(Theme.mono)
                .foregroundStyle(Theme.ink2)
            Text(engineLabel)
                .font(Theme.mono)
                .foregroundStyle(Theme.ink3)

            Text("·").font(Theme.mono).foregroundStyle(Theme.lineStrong)

            Text(L("status.preset", L(model.settings.preset.titleKey)))
                .font(Theme.mono)
                .foregroundStyle(Theme.ink2)

            Text("·").font(Theme.mono).foregroundStyle(Theme.lineStrong)

            Text(L("status.stems", Int64(model.settings.engineStems.count)))
                .font(Theme.mono)
                .foregroundStyle(Theme.ink2)

            Text("·").font(Theme.mono).foregroundStyle(Theme.lineStrong)

            Text(model.settings.format == .aac
                 ? L("setup.outputAAC", model.rateText)
                 : L("status.output", model.settings.format.label, model.settings.depth, model.rateText, model.settings.normalize ? L("status.normalized") : L("status.raw")))
                .font(Theme.mono)
                .foregroundStyle(Theme.ink2)

            Spacer(minLength: 12)

            Text("Output")
                .font(Theme.mono)
                .foregroundStyle(Theme.ink3)
            Text(model.shortOutputPath)
                .font(Theme.mono)
                .foregroundStyle(Theme.ink2)
                .lineLimit(1)
                .truncationMode(.middle)
        }
        .padding(.horizontal, 28)
        .frame(height: 34)
        .background(Theme.window)
        .hairlineTop()
    }
}

// MARK: - Engine chip

struct EngineChip: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        HStack(spacing: 6) {
            StatusDot(color: model.engineReady ? Theme.green : Theme.accent)
            Text(L("queue.engineChip"))
                .font(Theme.mono)
                .foregroundStyle(Theme.ink2)
        }
        .padding(.horizontal, 10)
        .frame(height: 24)
        .background(Theme.card)
        .clipShape(Capsule())
        .overlay(Capsule().strokeBorder(Theme.line, lineWidth: 1))
    }
}

// MARK: - Screen heading

struct ScreenHeading: View {
    var eyebrow: String
    var lead: String
    var emphasis: String
    var sub: String
    var trailing: AnyView?

    init(eyebrow: String, lead: String, emphasis: String, sub: String) {
        self.eyebrow = eyebrow
        self.lead = lead
        self.emphasis = emphasis
        self.sub = sub
        self.trailing = nil
    }

    init<Trailing: View>(eyebrow: String, lead: String, emphasis: String, sub: String, @ViewBuilder trailing: () -> Trailing) {
        self.eyebrow = eyebrow
        self.lead = lead
        self.emphasis = emphasis
        self.sub = sub
        self.trailing = AnyView(trailing())
    }

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            VStack(alignment: .leading, spacing: 7) {
                Text(eyebrow)
                    .font(Theme.eyebrow)
                    .tracking(1.3)
                    .textCase(.uppercase)
                    .foregroundStyle(Theme.ink3)

                (
                    Text(lead)
                    + Text(" ")
                    + Text(emphasis).font(Theme.titleSerif).foregroundStyle(Theme.accent)
                )
                .font(Theme.title)
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)

                Text(sub)
                    .font(Theme.sub)
                    .foregroundStyle(Theme.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 12)
            if let trailing { trailing }
        }
    }
}

// MARK: - Setup bar

struct SetupBar: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model

        HStack(alignment: .center, spacing: 0) {
            VStack(alignment: .leading, spacing: 8) {
                Text(L("setup.preset"))
                    .font(Theme.label)
                    .foregroundStyle(Theme.ink3)
                SegmentedControl(
                    options: Preset.allCases.map { .init($0, L($0.titleKey)) },
                    selection: $model.settings.preset
                )
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Divider().overlay(Theme.line).frame(height: 44).padding(.horizontal, 20)

            VStack(alignment: .leading, spacing: 8) {
                Text(L("setup.stems"))
                    .font(Theme.label)
                    .foregroundStyle(Theme.ink3)
                HStack(spacing: 6) {
                    ForEach([Stem.vocals, .drums, .bass, .other]) { stem in
                        StemChip(title: L(stem.titleKey), on: model.settings.stems.contains(stem)) {
                            toggle(stem)
                        }
                    }
                    StemChip(
                        title: L(Stem.instrumental.titleKey),
                        on: model.settings.saveInstrumental
                    ) {
                        model.settings.saveInstrumental.toggle()
                    }
                    .help(model.settings.saveInstrumental ? L("setup.instrumentalAlong") : L("setup.noInstrumental"))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Divider().overlay(Theme.line).frame(height: 44).padding(.horizontal, 20)

            VStack(alignment: .leading, spacing: 8) {
                Text(L("setup.outputSummary.eyebrow"))
                    .font(Theme.label)
                    .foregroundStyle(Theme.ink3)
                HStack(spacing: 10) {
                    Text(model.outputDescription)
                        .font(Theme.body)
                        .foregroundStyle(Theme.ink2)
                    Button(L("setup.outputButton")) {
                        model.showSettings = true
                    }
                    .buttonStyle(GhostButtonStyle(tiny: true))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
        .cardSurface()
    }

    private func toggle(_ stem: Stem) {
        var next = model.settings.stems
        if next.contains(stem) {
            // Keep at least one of the four sources selected.
            let others = next.subtracting([stem])
            if !others.isEmpty { next.remove(stem) }
        } else {
            next.insert(stem)
        }
        model.settings.stems = next
    }
}

// MARK: - Drop zone

struct DropZone: View {
    @Environment(AppModel.self) private var model
    @State private var isTargeted = false
    @State private var showImporter = false

    var body: some View {
        VStack(spacing: 9) {
            ZStack {
                Circle()
                    .fill(isTargeted ? Theme.accentSoft : Theme.softFill)
                    .overlay(Circle().strokeBorder(isTargeted ? Theme.accentLine : Theme.line, lineWidth: 1))
                WaveBars(heights: WaveBars.dropHeights, color: isTargeted ? Theme.accent : Theme.ink3)
                    .scaleEffect(0.78)
            }
            .frame(width: 52, height: 52)

            Text(L("drop.title"))
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Theme.ink)

            Button(L("drop.choose")) { showImporter = true }
                .buttonStyle(GhostButtonStyle(tiny: true))

            HStack(spacing: 6) {
                Text(L("drop.hint"))
                Text("·")
                Text(L("drop.formats"))
            }
            .font(Theme.meta)
            .foregroundStyle(Theme.ink3)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 22)
        .background(
            RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                .fill(isTargeted ? Theme.accentSoft.opacity(0.55) : Theme.softFill.opacity(0.6))
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                .strokeBorder(
                    isTargeted ? Theme.accent : Theme.lineStrong,
                    style: StrokeStyle(lineWidth: 1, dash: [5, 4])
                )
        )
        .dropDestination(for: URL.self) { urls, _ in
            model.addFiles(urls)
            return true
        } isTargeted: { targeted in
            isTargeted = targeted
        }
        .onTapGesture { showImporter = true }
        .fileImporter(
            isPresented: $showImporter,
            allowedContentTypes: [.audio, .mp3, .wav, .mpeg4Audio, .aiff, .folder],
            allowsMultipleSelection: true
        ) { result in
            if case .success(let urls) = result { model.addFiles(urls) }
        }
    }
}

// MARK: - Section cards

struct SectionCard<Content: View>: View {
    var title: String
    var accessory: AnyView?
    @ViewBuilder var content: Content

    init(title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.accessory = nil
        self.content = content()
    }

    init<Accessory: View>(title: String, @ViewBuilder accessory: () -> Accessory, @ViewBuilder content: () -> Content) {
        self.title = title
        self.accessory = AnyView(accessory())
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Text(title)
                    .font(Theme.sectionTitle)
                    .foregroundStyle(Theme.ink)
                Spacer()
                if let accessory { accessory }
            }
            .padding(.horizontal, 18)
            .padding(.top, 14)
            .padding(.bottom, 12)

            content
        }
        .cardSurface()
    }
}

// MARK: - Empty states

struct QueueEmptyState: View {
    var body: some View {
        VStack(spacing: 6) {
            Text(L("queue.empty.title"))
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(Theme.ink2)
            Text(L("queue.empty.sub"))
                .font(Theme.meta)
                .foregroundStyle(Theme.ink3)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
        .padding(.horizontal, 24)
    }
}

// MARK: - Drop zone
