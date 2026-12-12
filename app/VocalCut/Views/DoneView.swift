import SwiftUI

// MARK: - Done screen

struct DoneView: View {
    @Environment(AppModel.self) private var model

    private var separatedCount: Int { model.doneJobs.count }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                ScreenHeading(
                    eyebrow: L("done.eyebrow"),
                    lead: L("done.title.lead"),
                    emphasis: L("done.title.em"),
                    sub: L("done.sub")
                ) {
                    EngineChip()
                }

                summaryCard

                if !model.jobs.isEmpty {
                    SectionCard(title: L("done.results")) {
                        JobRowList(jobs: model.jobs, onPreview: { job in
                            model.preview(job)
                        })
                    }
                }
            }
            .padding(.horizontal, Theme.bodySidePadding)
            .padding(.vertical, Theme.bodyPadding)
        }
    }

    // MARK: Summary

    private var summaryCard: some View {
        HStack(alignment: .center, spacing: 18) {
            ZStack {
                Circle().fill(Theme.greenSoft)
                Circle().strokeBorder(Theme.greenLine, lineWidth: 1)
                Image(systemName: "checkmark")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(Theme.green)
            }
            .frame(width: 52, height: 52)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 6) {
                if separatedCount > 0 {
                    Text(L("done.summary", Int64(separatedCount)))
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                    Text(L(
                        "done.meta",
                        Format.elapsed(model.sessionElapsed),
                        L(model.lastPreset.titleKey),
                        Int64(model.filesWritten)
                    ))
                    .font(Theme.meta)
                    .foregroundStyle(Theme.ink2)
                } else {
                    Text(L("done.none"))
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                }

                if !model.jobs.isEmpty {
                    Text(L("done.totalOf", Int64(model.jobs.count)))
                        .font(Theme.mono)
                        .foregroundStyle(Theme.ink3)
                }
            }

            Spacer(minLength: 16)

            HStack(spacing: 8) {
                Button(L("action.startOver")) { model.startOver() }
                    .buttonStyle(GhostButtonStyle())
                Button(L("done.openFolder")) { model.openOutputFolder() }
                    .buttonStyle(PrimaryButtonStyle())
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 18)
        .cardSurface()
    }
}
