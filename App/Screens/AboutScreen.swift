import BoardUI
import Scanning
import SwiftUI

/// The version, the dedication, and what the app is made of (D-046, F41).
struct AboutScreen: View {
    @Environment(\.dismiss) private var dismiss
    @State private var license: Part?

    struct Part: Identifiable {
        let name: LocalizedStringResource
        let license: LocalizedStringResource
        /// The file with the licence's text, or where to read it.
        var file: String?
        var page: URL?
        var id: String { name.key }

        static let all = [
            Part(name: "Mateo's own code, pieces and sounds", license: "GNU General Public License, version 3 or later", file: "GPL-3.0"),
            Part(name: "Stockfish 19 and its network", license: "GNU General Public License, version 3 or later", file: "GPL-3.0"),
            Part(name: "Maia-3, converted for Apple devices", license: "GNU Affero General Public License, version 3",
                 page: URL(string: "https://www.gnu.org/licenses/agpl-3.0.html")),
            Part(name: "GRDB 7", license: "MIT License", file: "GRDB"),
            Part(name: "Puzzles and opening names by Lichess", license: "Creative Commons CC0, free for any use",
                 page: URL(string: "https://creativecommons.org/publicdomain/zero/1.0/")),
            Part(name: "ChessQ by Joël Seytre, only if you download it to scan a board", license: "PolyForm Noncommercial License 1.0.0",
                 page: ScanModelFile.nano.license),
        ]
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                Button("Done") { dismiss() }
                    .voice(.action)
                    .frame(minWidth: Target.least, minHeight: Target.least)
                    .contentShape(.rect)
                    .buttonStyle(.plain)
                    .keyboardShortcut(.cancelAction)
            }
            .padding(.horizontal, Space.xl)
            .padding(.top, Space.l)
            ScrollView {
                VStack(alignment: .leading, spacing: Space.xl) {
                    VStack(alignment: .leading, spacing: Space.xs) {
                        Text(verbatim: "Mateo").voice(.headline).accessibilityAddTraits(.isHeader)
                        Text("Version \(Self.version)").foregroundStyle(.soft).accessibilityIdentifier("version")
                    }
                    Text("For Mateo, who got me playing again, and who'd sooner sacrifice his queen than his tiramisu.")
                    VStack(alignment: .leading, spacing: 0) {
                        Text("What it's made of").font(.subheadline).foregroundStyle(.soft).accessibilityAddTraits(.isHeader)
                            .padding(.bottom, Space.s)
                        ForEach(Part.all) { part in
                            if let page = part.page {
                                Link(destination: page) { line(part, symbol: "arrow.up.right") }.buttonStyle(.plain)
                            } else {
                                Button { license = part } label: { line(part, symbol: "chevron.right") }.buttonStyle(.plain)
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(Space.xl)
            }
        }
        .foregroundStyle(.ink)
        .background(PageBackground())
        .sheet(item: $license) { LicenseText(part: $0) }
        #if os(macOS)
        .frame(width: 460, height: 560)
        #endif
    }

    private func line(_ part: Part, symbol: String) -> some View {
        HStack(spacing: Space.m) {
            VStack(alignment: .leading, spacing: 0) {
                Text(part.name)
                Text(part.license).font(.subheadline).foregroundStyle(.soft)
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            Image(systemName: symbol).imageScale(.small).foregroundStyle(.soft).accessibilityHidden(true)
        }
        .padding(.vertical, Space.s)
        .frame(minHeight: Target.least)
        .contentShape(.rect)
        .overlay(alignment: .bottom) { Rule() }
    }

    private static var version: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "" }
}

private struct LicenseText: View {
    let part: AboutScreen.Part
    @State private var paragraphs: [String] = []
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            ScreenHeader(title: String(localized: part.name), close: { dismiss() })
                .padding(.horizontal, Space.m)
                .padding(.top, Space.m)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: Space.s) {
                    ForEach(paragraphs.indices, id: \.self) { Text(verbatim: paragraphs[$0]).font(.callout) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(Space.xl)
            }
        }
        .foregroundStyle(.ink)
        .background(PageBackground())
        .task { paragraphs = Self.text(part.file) }
        #if os(macOS)
        .frame(width: 520, height: 600)
        #endif
    }

    /// The files break their lines for a wide page. On a narrow one, whole paragraphs read better.
    static func text(_ file: String?) -> [String] {
        guard let url = Bundle.main.url(forResource: file, withExtension: "txt"), let text = try? String(contentsOf: url, encoding: .utf8) else { return [] }
        return text.components(separatedBy: "\n\n")
            .map { $0.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.joined(separator: " ") }
            .filter { !$0.isEmpty }
    }
}
