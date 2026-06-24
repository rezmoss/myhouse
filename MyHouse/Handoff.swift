import Foundation

// Builds a clean, shareable "How this house works" guide from everything captured.
// Private items (codes/passwords) are intentionally excluded so it's safe to send to
// a house-sitter, a guest, or the next owner.
enum Handoff {
    static func guide(places: [Place], assets: [Asset], tasks: [MaintenanceTask], contractors: [Contractor]) -> String {
        var out = "🏠 HOW THIS HOUSE WORKS\n"
        out += "A quick guide to the essentials.\n"

        // Emergency shutoffs
        let shutoffs = places.filter { !$0.shutoffRaw.isEmpty }
        if !shutoffs.isEmpty {
            out += "\n— EMERGENCY SHUTOFFS —\n"
            for s in shutoffs.sorted(by: { $0.shutoffRaw < $1.shutoffRaw }) {
                out += "• \(s.title)\n"
                if !s.location.isEmpty { out += "   Where: \(s.location)\n" }
                if !s.details.isEmpty { out += "   How: \(s.details)\n" }
            }
        }

        // Electrical panel(s)
        let panels = places.filter { $0.kind == .panel }
        for panel in panels {
            out += "\n— \(panel.title.uppercased()) —\n"
            if !panel.location.isEmpty { out += "Location: \(panel.location)\n" }
            for b in panel.breakerList where !b.label.isEmpty {
                out += "  \(b.number) — \(b.label)\n"
            }
        }

        // Where things are
        let general = places.filter { $0.shutoffRaw.isEmpty && $0.kind != .panel && !$0.isSecret }
        if !general.isEmpty {
            out += "\n— WHERE THINGS ARE —\n"
            for p in general.sorted(by: { $0.title < $1.title }) {
                out += "• \(p.title)"
                if !p.location.isEmpty { out += " — \(p.location)" }
                out += "\n"
                if !p.details.isEmpty { out += "   \(p.details)\n" }
            }
        }

        // Systems
        if !assets.isEmpty {
            out += "\n— SYSTEMS & APPLIANCES —\n"
            for a in assets.sorted(by: { $0.name < $1.name }) {
                out += "• \(a.name)"
                if let y = a.replacementYear { out += " (plan to replace ~\(y))" }
                out += "\n"
            }
        }

        // Maintenance
        if !tasks.isEmpty {
            out += "\n— MAINTENANCE SCHEDULE —\n"
            for t in tasks.sorted(by: { $0.title < $1.title }) where t.isScheduled {
                out += "• \(t.title) — \(t.intervalText.lowercased())\n"
            }
        }

        // Contacts
        if !contractors.isEmpty {
            out += "\n— PEOPLE TO CALL —\n"
            for c in contractors.sorted(by: { $0.name < $1.name }) {
                out += "• \(c.subtitle.isEmpty ? "" : c.subtitle + ": ")\(c.name)"
                if !c.phone.isEmpty { out += " — \(c.phone)" }
                out += "\n"
            }
        }

        let hasSecret = places.contains { $0.isSecret }
        if hasSecret {
            out += "\n(Private items like codes & passwords were left out of this guide.)\n"
        }
        return out
    }
}
