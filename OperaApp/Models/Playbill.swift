//
//  Playbill.swift
//  OperaApp
//
//  Opera houses and what they are playing.
//

import Foundation

struct OperaHouse: Decodable, Identifiable, Hashable {
    let id: UUID
    let slug: String
    let name: String
    let nameEn: String?
    let city: String
    let country: String
    let website: String?
    let playbillUrl: String?
    /// The house's own time zone. A curtain time is the time on the wall of
    /// that theatre, whatever zone the phone happens to be in.
    let timezone: String

    var timeZone: TimeZone { TimeZone(identifier: timezone) ?? .current }
}

struct PlaybillEntry: Decodable, Identifiable, Hashable {
    let id: UUID
    let houseId: UUID
    /// The catalogue work this performance is of, when the title was matched.
    let operaId: UUID?
    let workTitle: String
    let startsAt: Date
    let url: String?
}
