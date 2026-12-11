//
//  PlaybillView.swift
//  OperaApp
//
//  The playbill: opera houses, what each is playing, and the houses you keep.
//

import SwiftUI

struct PlaybillView: View {
    @EnvironmentObject var authService: AuthenticationService
    @StateObject private var model = PlaybillViewModel()

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) {
                    if model.isLoading && model.houses.isEmpty {
                        ProgressView().tint(.white).frame(maxWidth: .infinity).padding(.top, 60)
                    } else if let message = model.errorMessage, model.houses.isEmpty {
                        PlaybillMessage(title: "The playbill didn't load", detail: message)
                    } else {
                        if !model.savedHouses.isEmpty {
                            PlaybillSectionTitle("Your houses")
                            ForEach(model.savedHouses) { house in row(house) }
                            PlaybillSectionTitle("All houses")
                        }
                        ForEach(model.otherHouses) { house in row(house) }
                    }
                }
                .padding()
            }
            .background(Color.black)
            .navigationTitle("Playbill")
            .navigationDestination(for: OperaHouse.self) { house in
                HousePlaybillView(house: house, model: model)
            }
            .navigationDestination(for: UUID.self) { operaId in
                OperaDetailView(operaId: operaId.uuidString.lowercased())
            }
        }
        .task { await model.load(signedIn: authService.isAuthenticated) }
    }

    private func row(_ house: OperaHouse) -> some View {
        NavigationLink(value: house) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(house.name)
                        .font(.system(.headline, design: .serif))
                        .foregroundColor(.white)
                        .multilineTextAlignment(.leading)
                    Text("\(house.city), \(house.country)")
                        .font(.subheadline)
                        .foregroundColor(.white.opacity(0.7))
                }
                Spacer()
                if model.savedIds.contains(house.id) {
                    Image(systemName: "bookmark.fill").foregroundColor(.white.opacity(0.8))
                }
                Image(systemName: "chevron.right").foregroundColor(.white.opacity(0.5))
            }
            .padding()
            .background(Color.white.opacity(0.05))
            .cornerRadius(12)
        }
    }
}

struct HousePlaybillView: View {
    let house: OperaHouse
    @ObservedObject var model: PlaybillViewModel
    @EnvironmentObject var authService: AuthenticationService
    @State private var entries: [PlaybillEntry] = []
    @State private var isLoading = true
    @State private var errorMessage: String?

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 10) {
                Text("\(house.city), \(house.country)")
                    .font(.subheadline)
                    .foregroundColor(.white.opacity(0.7))

                if isLoading {
                    ProgressView().tint(.white).frame(maxWidth: .infinity).padding(.top, 60)
                } else if let errorMessage {
                    PlaybillMessage(title: "The playbill didn't load", detail: errorMessage)
                } else if entries.isEmpty {
                    PlaybillMessage(
                        title: "Nothing announced yet",
                        detail: "We have no upcoming performances for this house.")
                } else {
                    ForEach(months, id: \.title) { month in
                        PlaybillSectionTitle(month.title)
                        ForEach(month.entries) { entry in PlaybillEntryRow(entry: entry, house: house) }
                    }
                    Text("Times are \(house.city) time.")
                        .font(.footnote)
                        .foregroundColor(.white.opacity(0.5))
                        .padding(.top, 8)
                }
            }
            .padding()
        }
        .background(Color.black)
        .navigationTitle(house.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if authService.isAuthenticated {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        Task { await model.toggleSaved(house) }
                    } label: {
                        Image(systemName: model.savedIds.contains(house.id) ? "bookmark.fill" : "bookmark")
                    }
                    .accessibilityLabel(model.savedIds.contains(house.id) ? "Remove from your houses" : "Save to your houses")
                }
            }
        }
        .task {
            do {
                entries = try await APIService.shared.fetchPlaybill(houseId: house.id)
            } catch {
                errorMessage = error.localizedDescription
            }
            isLoading = false
        }
    }

    /// Entries grouped by calendar month in the house's own time zone, so a
    /// late performance on the 31st is not filed under next month for a
    /// viewer further east.
    private var months: [(title: String, entries: [PlaybillEntry])] {
        let formatter = DateFormatter()
        formatter.timeZone = house.timeZone
        formatter.setLocalizedDateFormatFromTemplate("LLLL yyyy")
        var result: [(title: String, entries: [PlaybillEntry])] = []
        for entry in entries {
            let title = formatter.string(from: entry.startsAt)
            if result.last?.title == title {
                result[result.count - 1].entries.append(entry)
            } else {
                result.append((title, [entry]))
            }
        }
        return result
    }
}

struct PlaybillEntryRow: View {
    let entry: PlaybillEntry
    let house: OperaHouse

    private func format(_ template: String) -> String {
        let formatter = DateFormatter()
        formatter.timeZone = house.timeZone
        formatter.setLocalizedDateFormatFromTemplate(template)
        return formatter.string(from: entry.startsAt)
    }

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            // A performance matched to a catalogue work opens that work. The
            // ticket link sits beside it, not inside it: a link within a
            // link takes whichever tap it likes.
            if let operaId = entry.operaId {
                NavigationLink(value: operaId) { summary(cover: operaId) }
            } else {
                summary(cover: nil)
            }
            if let link = entry.url.flatMap(URL.init(string:)) {
                Link(destination: link) {
                    Image(systemName: "ticket").foregroundColor(.white.opacity(0.8))
                }
                .accessibilityLabel("Open on the theatre's site")
            }
        }
        .padding()
        .background(Color.white.opacity(0.05))
        .cornerRadius(12)
    }

    private func summary(cover operaId: UUID?) -> some View {
        HStack(alignment: .center, spacing: 14) {
            VStack(spacing: 2) {
                Text(format("d"))
                    .font(.system(.title2, design: .serif).weight(.bold))
                    .foregroundColor(.white)
                Text(format("EEE").uppercased())
                    .font(.caption2)
                    .foregroundColor(.white.opacity(0.6))
            }
            .frame(width: 44)

            if let operaId {
                OperaCover(id: operaId.uuidString.lowercased(), title: entry.workTitle,
                           composer: "", year: nil)
                    .frame(width: 36)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(entry.workTitle)
                    .font(.system(.headline, design: .serif))
                    .foregroundColor(.white)
                    .multilineTextAlignment(.leading)
                Text(format("jm"))
                    .font(.subheadline)
                    .foregroundColor(.white.opacity(0.7))
            }
            Spacer(minLength: 0)
        }
    }
}

struct PlaybillSectionTitle: View {
    let title: String
    init(_ title: String) { self.title = title }

    var body: some View {
        Text(title.uppercased())
            .font(.caption)
            .kerning(1.2)
            .foregroundColor(.white.opacity(0.6))
            .padding(.top, 12)
    }
}

struct PlaybillMessage: View {
    let title: String
    let detail: String

    var body: some View {
        VStack(spacing: 8) {
            Text(title).font(.system(.headline, design: .serif)).foregroundColor(.white)
            Text(detail).font(.subheadline).foregroundColor(.white.opacity(0.7))
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 60)
    }
}

@MainActor
final class PlaybillViewModel: ObservableObject {
    @Published var houses: [OperaHouse] = []
    @Published var savedIds: Set<UUID> = []
    @Published var isLoading = false
    @Published var errorMessage: String?

    var savedHouses: [OperaHouse] { houses.filter { savedIds.contains($0.id) } }
    var otherHouses: [OperaHouse] {
        savedHouses.isEmpty ? houses : houses.filter { !savedIds.contains($0.id) }
    }

    func load(signedIn: Bool) async {
        isLoading = true
        defer { isLoading = false }
        do {
            houses = try await APIService.shared.fetchHouses()
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
        // Saved houses are a nicety: failing to read them must not hide the
        // list of houses itself.
        if signedIn, let saved = try? await APIService.shared.fetchSavedHouseIds() {
            savedIds = saved
        }
    }

    func toggleSaved(_ house: OperaHouse) async {
        let wasSaved = savedIds.contains(house.id)
        // Shown at once, and put back if the server says no.
        if wasSaved { savedIds.remove(house.id) } else { savedIds.insert(house.id) }
        do {
            try await APIService.shared.setHouse(house.id, saved: !wasSaved)
        } catch {
            if wasSaved { savedIds.insert(house.id) } else { savedIds.remove(house.id) }
        }
    }
}
