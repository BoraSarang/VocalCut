import SwiftUI

struct RootView: View {
    @Environment(AppModel.self) private var model

    private var screenID: String {
        switch model.screen {
        case .queue: return "queue"
        case .done: return "done"
        case .preview(let id): return "preview-\(id.uuidString)"
        }
    }

    var body: some View {
        @Bindable var model = model

        VStack(spacing: 0) {
            TitleBar()
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            StatusBar()
        }
        .background(Theme.window)
        .animation(.easeInOut(duration: 0.16), value: screenID)
        .sheet(isPresented: $model.showSettings) {
            SettingsSheet(initial: model.settings)
        }
        .alert(
            model.alert?.title ?? "",
            isPresented: Binding(
                get: { model.alert != nil },
                set: { if !$0 { model.alert = nil } }
            ),
            presenting: model.alert
        ) { _ in
            Button("OK", role: .cancel) { model.alert = nil }
        } message: { payload in
            Text(payload.message)
        }
        .onOpenURL { url in
            model.addFiles([url])
        }
        .onReceive(NotificationCenter.default.publisher(for: .vocalCutChooseFiles)) { _ in
            model.chooseFiles()
        }
    }

    @ViewBuilder
    private var content: some View {
        switch model.screen {
        case .queue:
            QueueView()
                .transition(.opacity)
        case .done:
            DoneView()
                .transition(.opacity)
        case .preview(let id):
            if let job = model.job(withID: id) {
                PreviewView(job: job)
                    .transition(.opacity)
            } else {
                DoneView()
            }
        }
    }
}
