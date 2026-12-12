import SwiftUI

// MARK: - Queue screen

struct QueueView: View {
    @Environment(AppModel.self) private var model

    @State private var trimTarget: Job?

    private var canClear: Bool {
        model.jobs.contains { $0.state == .done || $0.state == .cancelled }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                ScreenHeading(
                    eyebrow: L("queue.eyebrow"),
                    lead: L("queue.title.lead"),
                    emphasis: L("queue.title.em"),
                    sub: L("queue.sub")
                ) {
                    EngineChip()
                }

                SetupBar()

                DropZone()

                SectionCard(title: L("queue.head")) {
                    HStack(spacing: 10) {
                        if model.canStartQueue {
                            Button(L("queue.start")) { model.startQueue() }
                                .buttonStyle(PrimaryButtonStyle(height: 27))
                                .help(L("queue.start.help"))
                        }
                        if canClear {
                            Button(L("queue.clear")) { model.clearCompleted() }
                                .buttonStyle(LinkButtonStyle())
                        }
                    }
                } content: {
                    if model.jobs.isEmpty {
                        QueueEmptyState()
                    } else {
                        JobRowList(
                            jobs: model.jobs,
                            onTrim: { job in trimTarget = job }
                        )
                    }
                }
            }
            .padding(.horizontal, Theme.bodySidePadding)
            .padding(.vertical, Theme.bodyPadding)
        }
        .sheet(item: $trimTarget) { job in
            TrimSheet(job: job)
        }
    }
}
