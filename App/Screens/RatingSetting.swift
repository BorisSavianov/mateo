import BoardUI
import SwiftUI

/// Your Chess.com rating, if you like. Reviews use it to judge what players at your level find.
struct RatingSetting: View {
    let app: AppModel
    @State private var text = ""
    /// What is saved, so that only a change is written.
    @State private var saved: Int?
    @FocusState private var typing: Bool
    @Environment(\.colorScheme) private var scheme

    /// Chess.com's ratings start at 100, and nobody's is above this.
    private static let range = 100...3500

    var body: some View {
        Section {
            LabeledContent("Chess.com rating") {
                TextField("None", text: $text)
                    .multilineTextAlignment(.trailing)
                    .focused($typing)
                    #if os(iOS)
                    .keyboardType(.numberPad)
                    #endif
                    .onSubmit(save)
                    .accessibilityLabel(Text("Chess.com rating"))
                    .accessibilityIdentifier("rating")
            }
        } header: {
            SectionRule()
        } footer: {
            Text("Your rapid rating, if you have one. Reviews use it to judge what players at your level find.")
                .foregroundStyle(.soft)
        }
        .ruledRows(scheme)
        .task(id: app.database != nil) {
            let rating = try? await app.database?.chessComRating()
            saved = rating.flatMap { $0 }
            text = saved.map(String.init) ?? ""
        }
        .onChange(of: typing) { if !typing { save() } }
        .onDisappear(perform: save)
    }

    /// An empty field clears the rating. Anything else that isn't a rating is put back as it was.
    private func save() {
        let entered = Int(text.trimmingCharacters(in: .whitespaces))
        let rating = entered.flatMap { Self.range.contains($0) ? $0 : nil }
        guard rating != nil || text.isEmpty else {
            text = saved.map(String.init) ?? ""
            return
        }
        guard rating != saved, let database = app.database else { return }
        saved = rating
        Task { try? await database.setChessComRating(rating) }
    }
}
