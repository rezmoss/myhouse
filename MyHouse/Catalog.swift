import Foundation

// The built-in maintenance catalog. This is a MENU, not a form. Nothing is added
// to the user's house until they tap to adopt it. Intervals are sensible defaults
// from common homeowner guidance and stay fully editable afterward.

struct CatalogTask: Identifiable {
    let id = UUID()
    let title: String
    let category: String
    let count: Int           // 0 = season-driven, no fixed interval
    let unit: IntervalUnit
    let season: Season?
    let hint: String
}

struct CatalogAsset: Identifiable {
    let id = UUID()
    let name: String
    let category: String
    let lifespanYears: Int
    let hint: String
}

enum Catalog {
    // Common categories for household items. The user can also type their own.
    static let itemCategories: [String] = [
        "Appliances", "Kitchen", "Bathroom", "Laundry",
        "HVAC / Heating & Cooling", "Plumbing", "Electrical", "Water heater",
        "Roof & Gutters", "Exterior / Siding", "Windows & Doors", "Flooring",
        "Garage", "Pool & Spa", "Outdoor & Yard", "Safety & Security",
        "Lighting", "Electronics", "Furniture", "Structure / Foundation", "Other",
    ]

    static let tasks: [CatalogTask] = [
        // Monthly
        .init(title: "Test smoke & CO detectors", category: "Safety", count: 1, unit: .month, season: nil, hint: "Press test on each unit"),
        .init(title: "Check HVAC filter", category: "HVAC", count: 1, unit: .month, season: nil, hint: "Replace if it looks dirty"),
        .init(title: "Look over water heater", category: "Plumbing", count: 1, unit: .month, season: nil, hint: "Leaks, rust, odd noises"),
        // Every few months
        .init(title: "Replace furnace / HVAC filter", category: "HVAC", count: 3, unit: .month, season: nil, hint: "Monthly with pets or allergies"),
        .init(title: "Replace detector batteries", category: "Safety", count: 6, unit: .month, season: nil, hint: "Twice a year"),
        .init(title: "Test sump pump", category: "Plumbing", count: 6, unit: .month, season: nil, hint: "Before rainy season"),
        .init(title: "Clean gutters", category: "Exterior", count: 6, unit: .month, season: nil, hint: "Spring after pollen, late fall after leaves"),
        // Annual
        .init(title: "Furnace / heating tune-up", category: "HVAC", count: 1, unit: .year, season: .fall, hint: "Book a pro in Sept–Oct"),
        .init(title: "AC tune-up", category: "HVAC", count: 1, unit: .year, season: .spring, hint: "Before cooling season"),
        .init(title: "Flush water heater", category: "Plumbing", count: 1, unit: .year, season: nil, hint: "Drain sediment, test relief valve"),
        .init(title: "Clean dryer vent", category: "Safety", count: 1, unit: .year, season: nil, hint: "Lint is a fire risk"),
        .init(title: "Chimney inspection & sweep", category: "Safety", count: 1, unit: .year, season: nil, hint: "Before burning season"),
        .init(title: "Roof inspection", category: "Exterior", count: 1, unit: .year, season: nil, hint: "Look for damage and wear"),
        .init(title: "Test well water", category: "Plumbing", count: 1, unit: .year, season: nil, hint: "Bacteria, nitrates (if on a well)"),
        .init(title: "Septic inspection", category: "Plumbing", count: 1, unit: .year, season: nil, hint: "If on septic"),
        // Multi-year
        .init(title: "Pump septic tank", category: "Plumbing", count: 3, unit: .year, season: nil, hint: "Roughly every 2–3 years"),
        .init(title: "Clean air ducts", category: "HVAC", count: 4, unit: .year, season: nil, hint: "Roughly every 3–5 years"),
        // Seasonal (surfaced when the season comes)
        .init(title: "Open the pool", category: "Pool", count: 0, unit: .year, season: .spring, hint: "Start-of-season opening steps"),
        .init(title: "Close the pool", category: "Pool", count: 0, unit: .year, season: .fall, hint: "Winterize before freezing"),
        .init(title: "Start irrigation system", category: "Exterior", count: 0, unit: .year, season: .spring, hint: "Turn on and check heads"),
        .init(title: "Blow out irrigation lines", category: "Exterior", count: 0, unit: .year, season: .fall, hint: "Before first freeze"),
        .init(title: "Disconnect hoses, cover faucets", category: "Exterior", count: 0, unit: .year, season: .fall, hint: "Prevent burst pipes"),
        .init(title: "Reverse ceiling fans", category: "Interior", count: 0, unit: .year, season: .winter, hint: "Clockwise pushes warm air down"),
        .init(title: "Power-wash exterior / deck", category: "Exterior", count: 0, unit: .year, season: .spring, hint: "Siding, deck, patio"),
    ]

    static let assets: [CatalogAsset] = [
        .init(name: "Water heater", category: "Plumbing", lifespanYears: 10, hint: "Tank ~8–12 yr, tankless ~20 yr"),
        .init(name: "Furnace", category: "HVAC", lifespanYears: 18, hint: "Typically 15–20 yr"),
        .init(name: "Central AC", category: "HVAC", lifespanYears: 13, hint: "Typically 10–15 yr"),
        .init(name: "Roof", category: "Exterior", lifespanYears: 22, hint: "Asphalt shingle ~20–25 yr"),
        .init(name: "Smoke / CO alarms", category: "Safety", lifespanYears: 10, hint: "Replace the unit at 10 yr"),
        .init(name: "Sump pump", category: "Plumbing", lifespanYears: 10, hint: "~10 yr"),
        .init(name: "Dishwasher", category: "Appliance", lifespanYears: 10, hint: "~10 yr"),
        .init(name: "Water softener", category: "Plumbing", lifespanYears: 15, hint: "~10–20 yr"),
    ]
}
