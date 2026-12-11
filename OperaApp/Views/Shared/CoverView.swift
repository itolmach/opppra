//
//  CoverView.swift
//  OperaApp
//
//  A cover for every opera and every composer, drawn by the app.
//
//  The catalogue has no picture of its own for most works, so the cover is
//  made from what it does know: the century sets the colour, and the work's
//  id sets the drawing -- an auditorium seen from above, with its tiers, its
//  boxes and one lit seat. The same id always gives the same cover, on every
//  device, with nothing to download or store.
//

import SwiftUI

/// The colours of a cover, chosen by the century of the premiere.
struct CoverPalette {
    let ground: Color
    let ink: Color
    let accent: Color

    init(year: Int?) {
        func rgb(_ hex: UInt32) -> Color {
            Color(red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
        }
        let hex: (UInt32, UInt32, UInt32)
        switch year {
        case nil: hex = (0x2B2A31, 0xE6E1D6, 0xC9A24A)            // year unknown
        case .some(..<1750): hex = (0x1F3A34, 0xEADFC4, 0xC9A24A) // baroque green
        case .some(..<1820): hex = (0xDFE5E8, 0x1C2A3A, 0xA8433A) // classical pale blue
        case .some(..<1900): hex = (0x6B1F2A, 0xF1E3C8, 0xD2AE5C) // romantic burgundy
        case .some(..<1960): hex = (0x1B2440, 0xE8E2D2, 0xD9843B) // modern navy
        default: hex = (0xE9E5DB, 0x15171A, 0x2747D6)             // contemporary paper
        }
        ground = rgb(hex.0); ink = rgb(hex.1); accent = rgb(hex.2)
    }
}

/// A small repeatable random source, seeded from a string. The system
/// generator is seeded per launch, so it cannot be used: a cover has to be
/// the same tomorrow and on someone else's phone.
struct CoverRandom {
    private var state: UInt32

    init(seed: String) {
        var hash: UInt32 = 2_166_136_261
        for byte in seed.utf8 {
            hash ^= UInt32(byte)
            hash = hash &* 16_777_619
        }
        state = hash
    }

    /// The next value in 0..<1.
    mutating func next() -> Double {
        state = state &+ 0x6D2B_79F5
        var t = (state ^ (state >> 15)) &* (1 | state)
        t = (t &+ ((t ^ (t >> 7)) &* (61 | t))) ^ t
        return Double(t ^ (t >> 14)) / 4_294_967_296
    }

    mutating func int(below bound: Int) -> Int {
        min(bound - 1, Int(next() * Double(bound)))
    }
}

struct OperaCover: View {
    let id: String
    let title: String
    let composer: String
    let year: Int?

    init(id: String, title: String, composer: String, year: Int?) {
        // Lowercased, because the same uuid arrives in either case depending
        // on which screen it came through, and the drawing is seeded by it.
        self.id = id.lowercased()
        self.title = title
        self.composer = composer
        self.year = year
    }

    init(opera: Opera) {
        self.init(id: opera.id, title: opera.title, composer: opera.composer,
                  year: opera.premiereYear)
    }

    var body: some View {
        let palette = CoverPalette(year: year)
        GeometryReader { proxy in
            let width = proxy.size.width
            // Below this the words would be unreadable, so a thumbnail is
            // the drawing alone, centred.
            let showsText = width >= 110
            ZStack {
                palette.ground
                Canvas { context, size in
                    Self.drawHall(in: &context, size: size, seed: id,
                                  palette: palette, centred: !showsText)
                }
                if showsText {
                    VStack(spacing: 0) {
                        Text(composer.uppercased())
                            .font(.system(size: width * 0.036, weight: .semibold))
                            .kerning(width * 0.005)
                            .foregroundColor(palette.ink.opacity(0.8))
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                            .padding(.top, width * 0.09)
                        Spacer()
                        Text(title)
                            .font(.system(size: width * 0.092, weight: .bold, design: .serif))
                            .foregroundColor(palette.ink)
                            .multilineTextAlignment(.center)
                            .lineLimit(4)
                            .minimumScaleFactor(0.6)
                            .frame(height: proxy.size.height * 0.26)
                        Text(year.map { String($0) } ?? " ")
                            .font(.system(size: width * 0.05, design: .serif).italic())
                            .foregroundColor(palette.accent)
                            .padding(.top, width * 0.02)
                            .padding(.bottom, width * 0.07)
                    }
                    .padding(.horizontal, width * 0.08)
                }
                Rectangle()
                    .strokeBorder(palette.ink.opacity(0.35), lineWidth: max(0.5, width / 300))
                    .padding(width / 30)
            }
        }
        .aspectRatio(3.0 / 4.0, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 3))
        .accessibilityElement()
        .accessibilityLabel("\(title), \(composer)")
    }

    /// The auditorium: horseshoe tiers open towards the stage, a row of
    /// boxes along each, one seat lit, and the stage's edge below.
    private static func drawHall(in context: inout GraphicsContext, size: CGSize, seed: String,
                                 palette: CoverPalette, centred: Bool) {
        var random = CoverRandom(seed: seed)
        let unit = size.width / 300
        let centre = CGPoint(x: size.width / 2,
                             y: centred ? size.height * 0.52 : size.height * 0.43)
        let scale: CGFloat = centred ? 1.35 * unit : unit
        let tiers = 3 + random.int(below: 3)
        let litTier = random.int(below: tiers)

        for tier in 0..<tiers {
            let radius: CGFloat = (46.0 + CGFloat(tier) * 17.0) * scale
            var horseshoe = Path()
            horseshoe.move(to: CGPoint(x: centre.x - radius, y: centre.y + 34 * scale))
            // Sampled, not addArc: SwiftUI's arc direction flips with the
            // coordinate space, and a horseshoe drawn the wrong way round
            // is a bowl.
            for step in 0...48 {
                let angle = Double.pi + Double.pi * Double(step) / 48
                let x: CGFloat = centre.x + CGFloat(cos(angle)) * radius
                let y: CGFloat = centre.y + CGFloat(sin(angle)) * radius
                horseshoe.addLine(to: CGPoint(x: x, y: y))
            }
            horseshoe.addLine(to: CGPoint(x: centre.x + radius, y: centre.y + 34 * scale))
            let strength: Double = 0.85 - Double(tier) * 0.1
            let line: CGFloat = (tier == 0 ? 2.0 : 1.2) * scale
            context.stroke(horseshoe, with: .color(palette.ink.opacity(strength)), lineWidth: line)

            let boxes = 7 + tier * 3
            let gap = random.int(below: boxes)
            for box in 0...boxes where box != gap {
                let angle = Double.pi + Double.pi * Double(box) / Double(boxes)
                let lit = tier == litTier && box == (gap + 3) % boxes
                // Spelled out step by step: as one expression the type
                // checker gives up on it.
                let dot: CGFloat = (lit ? 4.0 : 1.6) * scale
                let inner: CGFloat = radius - 7.0 * scale
                let x: CGFloat = centre.x + CGFloat(cos(angle)) * inner
                let y: CGFloat = centre.y + CGFloat(sin(angle)) * inner
                let seat = CGRect(x: x - dot, y: y - dot, width: dot * 2, height: dot * 2)
                let colour: Color = lit ? palette.accent : palette.ink.opacity(0.55)
                context.fill(Path(ellipseIn: seat), with: .color(colour))
            }
        }
        context.fill(
            Path(CGRect(x: centre.x - 40 * scale, y: centre.y + 44 * scale,
                        width: 80 * scale, height: 3 * scale)),
            with: .color(palette.accent))
    }
}

/// A composer with no portrait gets their initials in an oval frame, the way
/// a miniature would have been mounted. Faces are never generated.
struct ComposerMonogram: View {
    let name: String

    private var initials: String {
        let parts = name.split(separator: " ")
        let first = parts.first?.first.map(String.init) ?? ""
        let last = parts.count > 1 ? (parts.last?.first.map(String.init) ?? "") : ""
        return (first + last).uppercased()
    }

    var body: some View {
        let palette = CoverPalette(year: nil)
        GeometryReader { proxy in
            let width = proxy.size.width
            ZStack {
                palette.ground
                Ellipse()
                    .strokeBorder(palette.accent, lineWidth: max(1, width / 200))
                    .frame(width: width * 0.58, height: width * 0.7)
                Text(initials)
                    .font(.system(size: width * 0.22, weight: .bold, design: .serif))
                    .foregroundColor(palette.ink)
            }
        }
        .aspectRatio(3.0 / 4.0, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 3))
        .accessibilityElement()
        .accessibilityLabel(name)
    }
}

#Preview {
    HStack {
        OperaCover(id: "a", title: "La traviata", composer: "Giuseppe Verdi", year: 1853)
        OperaCover(id: "b", title: "Einstein on the Beach", composer: "Philip Glass", year: 1976)
        ComposerMonogram(name: "Lewis Spratlan")
    }
    .padding()
    .background(Color.black)
}
