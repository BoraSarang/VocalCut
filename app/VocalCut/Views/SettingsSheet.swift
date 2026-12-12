import AppKit
import SwiftUI

// MARK: - Settings sheet

/// Edits a private copy of the settings; nothing reaches `AppModel` until Save.
struct SettingsSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    @State private var draft: AppSettingsData

    init(initial: AppSettingsData) {
        _draft = State(initialValue: initial)
    }

    var body: some View {
        VStack(spacing: 0) {
            head
            Divider().overlay(Theme.line)
            bodyScroll
            foot
        }
        .frame(width: 560)
        .background(Theme.window)
        .onChange(of: draft.language) { _, language in
            L10n.shared.language = language
        }
        .onDisappear {
            // Escape or Save both land here; model.settings is the source of truth.
            L10n.shared.language = model.settings.language
        }
    }

    // MARK: Head

    private var head: some View {
        HStack(alignment: .top, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text(L("settings.title"))
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                Text(L("settings.sub"))
                    .font(Theme.meta)
                    .foregroundStyle(Theme.ink3)
            }
            Spacer(minLength: 12)
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .bold))
            }
            .buttonStyle(RoundIconButtonStyle())
            .help(L("settings.cancel"))
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
    }

    // MARK: Body

    private var bodyScroll: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                group(L("settings.outputFiles")) {
                    formatField
                    RowDivider()
                    depthField
                    RowDivider()
                    rateField
                    RowDivider()
                    toggleField(
                        L("settings.normalize"),
                        desc: L("settings.normalize.desc"),
                        isOn: $draft.normalize
                    )
                    RowDivider()
                    toggleField(
                        L("settings.instrumental"),
                        desc: L("settings.instrumental.desc"),
                        isOn: $draft.saveInstrumental
                    )
                    RowDivider()
                    folderField
                }

                group(L("settings.behavior")) {
                    languageField
                    RowDivider()
                    toggleField(
                        L("settings.quit"),
                        desc: L("settings.quit.desc"),
                        isOn: $draft.quitWhenQueueFinishes
                    )
                }

                Text(L("settings.modelNote"))
                    .font(Theme.meta)
                    .foregroundStyle(Theme.ink3)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 4)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
        }
        .frame(height: 424)
    }

    // MARK: Fields

    private var formatField: some View {
        field(L("settings.format"), desc: L("settings.format.desc")) {
            SegmentedControl(
                options: AudioFormat.allCases.map {
                    SegmentedControl<AudioFormat>.Option($0, $0.label)
                },
                selection: $draft.format
            )
            .layoutPriority(1)
        }
    }

    private var depthField: some View {
        field(
            L("settings.depth"),
            desc: draft.format.hasDepth ? nil : L("settings.depthUnavailable")
        ) {
            SegmentedControl(
                options: [
                    SegmentedControl<Int>.Option(16, "16-bit"),
                    SegmentedControl<Int>.Option(24, "24-bit")
                ],
                selection: Binding(
                    get: { draft.depth == 24 ? 24 : 16 },
                    set: { draft.depth = $0 }
                )
            )
            .disabled(!draft.format.hasDepth)
            .opacity(draft.format.hasDepth ? 1 : 0.45)
        }
    }

    private var rateField: some View {
        field(L("settings.rate"), desc: L("settings.rate.desc")) {
            SegmentedControl(
                options: SampleRate.allCases.map {
                    SegmentedControl<SampleRate>.Option($0, L($0.labelKey))
                },
                selection: $draft.rate
            )
            .layoutPriority(1)
        }
    }

    private var languageField: some View {
        field(L("settings.language")) {
            SegmentedControl(
                options: AppLanguage.allCases.map {
                    SegmentedControl<AppLanguage>.Option($0, L($0.titleKey))
                },
                selection: $draft.language
            )
        }
    }

    private var folderField: some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 3) {
                Text(L("settings.folder"))
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                Text(L("settings.folder.desc"))
                    .font(Theme.meta)
                    .foregroundStyle(Theme.ink3)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack(spacing: 10) {
                Text(shortPath(draft.resolvedOutputRoot))
                    .font(Theme.mono)
                    .foregroundStyle(Theme.ink2)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer(minLength: 8)
                Button(L("settings.choose")) {
                    chooseFolder()
                }
                .buttonStyle(GhostButtonStyle(tiny: true))
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private func toggleField(_ title: String, desc: String, isOn: Binding<Bool>) -> some View {
        field(title, desc: desc) {
            Toggle("", isOn: isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
                .tint(Theme.accent)
        }
    }

    // MARK: Building blocks

    private func group<Content: View>(
        _ title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .font(Theme.eyebrow)
                .tracking(0.9)
                .textCase(.uppercase)
                .foregroundStyle(Theme.ink3)
                .padding(.horizontal, 16)
                .padding(.top, 13)
                .padding(.bottom, 7)

            VStack(spacing: 0) {
                content()
            }
        }
        .padding(.bottom, 4)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Theme.line, lineWidth: 1)
        )
    }

    private func field<Control: View>(
        _ title: String,
        desc: String? = nil,
        @ViewBuilder control: () -> Control
    ) -> some View {
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                if let desc {
                    Text(desc)
                        .font(Theme.meta)
                        .foregroundStyle(Theme.ink3)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 12)
            control()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 11)
    }

    // MARK: Foot

    private var foot: some View {
        HStack(spacing: 10) {
            Spacer(minLength: 12)
            Button(L("settings.cancel")) {
                dismiss()
            }
            .buttonStyle(GhostButtonStyle())

            Button(L("settings.save")) {
                model.settings = draft
                dismiss()
            }
            .buttonStyle(PrimaryButtonStyle())
            .keyboardShortcut(.defaultAction)
            .disabled(draft.outputRoot.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
        .background(Theme.window)
        .hairlineTop()
    }

    // MARK: Helpers

    private func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = L("settings.choose")
        panel.directoryURL = draft.resolvedOutputRoot
        if panel.runModal() == .OK, let url = panel.url {
            draft.outputRoot = url.path
        }
    }

    private func shortPath(_ url: URL) -> String {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let path = url.path
        if path.hasPrefix(home) {
            return "~" + path.dropFirst(home.count)
        }
        return path
    }
}

// MARK: - Divider

private struct RowDivider: View {
    var body: some View {
        Rectangle()
            .fill(Theme.line)
            .frame(height: 1)
            .padding(.leading, 16)
    }
}
