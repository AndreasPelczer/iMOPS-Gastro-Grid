//
//  BranchenKatalog.swift
//  iMOPS-Gastro-Grid
//
//  Branchenunabhängiger Katalog: definiert Branchen mit
//  typischen Produktgruppen und Bereichen.
//  TheBrain speichert die Auswahl unter ^BETRIEB.*
//

import Foundation

// MARK: - Branche

struct Branche: Identifiable {
    let id: String
    let name: String
    let icon: String
    let produktgruppen: [Produktgruppe]
    let bereiche: [Betriebsbereich]
}

// MARK: - Katalog

enum BranchenKatalog {

    static let alle: [Branche] = [
        Branche(
            id: "gastronomie",
            name: "Gastronomie",
            icon: "fork.knife",
            produktgruppen: [
                Produktgruppe(id: "kueche",     name: "Küche",      icon: "frying.pan"),
                Produktgruppe(id: "baeckerei",  name: "Bäckerei",   icon: "birthday.cake"),
                Produktgruppe(id: "konditorei", name: "Konditorei", icon: "cup.and.saucer"),
                Produktgruppe(id: "fleisch",    name: "Fleisch",    icon: "fork.knife"),
                Produktgruppe(id: "fisch",      name: "Fisch",      icon: "fish"),
                Produktgruppe(id: "catering",   name: "Catering",   icon: "takeoutbag.and.cup.and.straw"),
            ],
            bereiche: [
                Betriebsbereich(id: "KUECHE",      name: "Küche",      icon: "flame"),
                Betriebsbereich(id: "LAGER",        name: "Lager",      icon: "archivebox"),
                Betriebsbereich(id: "KUEHLRAUM",    name: "Kühlraum",   icon: "thermometer.snowflake"),
                Betriebsbereich(id: "SPUELKUECHE",  name: "Spülküche",  icon: "drop.triangle"),
                Betriebsbereich(id: "GASTRAUM",     name: "Gastraum",   icon: "person.2"),
            ]
        ),

        Branche(
            id: "gesundheit",
            name: "Gesundheit & Pflege",
            icon: "cross.case",
            produktgruppen: [
                Produktgruppe(id: "verpflegung",   name: "Verpflegung",   icon: "fork.knife"),
                Produktgruppe(id: "waescherei",    name: "Wäscherei",     icon: "washer"),
                Produktgruppe(id: "desinfektion",  name: "Desinfektion",  icon: "spray.sparkles"),
                Produktgruppe(id: "medikamente",   name: "Medikamente",   icon: "pills"),
            ],
            bereiche: [
                Betriebsbereich(id: "STATION",     name: "Station",     icon: "bed.double"),
                Betriebsbereich(id: "KUECHE",      name: "Küche",       icon: "flame"),
                Betriebsbereich(id: "WAESCHEREI",  name: "Wäscherei",   icon: "washer"),
                Betriebsbereich(id: "LAGER",       name: "Lager",       icon: "archivebox"),
                Betriebsbereich(id: "EMPFANG",     name: "Empfang",     icon: "door.left.hand.open"),
            ]
        ),

        Branche(
            id: "bau_industrie",
            name: "Bau & Industrie",
            icon: "hammer",
            produktgruppen: [
                Produktgruppe(id: "fertigung",  name: "Fertigung",  icon: "gearshape.2"),
                Produktgruppe(id: "montage",    name: "Montage",    icon: "wrench.and.screwdriver"),
                Produktgruppe(id: "lager",      name: "Lager",      icon: "archivebox"),
                Produktgruppe(id: "transport",  name: "Transport",  icon: "truck.box"),
            ],
            bereiche: [
                Betriebsbereich(id: "HALLE",       name: "Halle",       icon: "building"),
                Betriebsbereich(id: "BAUSTELLE",   name: "Baustelle",   icon: "cone.striped"),
                Betriebsbereich(id: "BUERO",       name: "Büro",        icon: "desktopcomputer"),
                Betriebsbereich(id: "LAGER",       name: "Lager",       icon: "archivebox"),
                Betriebsbereich(id: "WERKSTATT",   name: "Werkstatt",   icon: "wrench.and.screwdriver"),
            ]
        ),

        Branche(
            id: "bildung",
            name: "Bildung & Erziehung",
            icon: "graduationcap",
            produktgruppen: [
                Produktgruppe(id: "mensa",      name: "Mensa",      icon: "fork.knife"),
                Produktgruppe(id: "betreuung",  name: "Betreuung",  icon: "figure.and.child.holdinghands"),
                Produktgruppe(id: "reinigung",  name: "Reinigung",  icon: "spray.sparkles"),
            ],
            bereiche: [
                Betriebsbereich(id: "MENSA",          name: "Mensa",          icon: "fork.knife"),
                Betriebsbereich(id: "KLASSENRAEUME",   name: "Klassenräume",   icon: "books.vertical"),
                Betriebsbereich(id: "KUECHE",          name: "Küche",          icon: "flame"),
                Betriebsbereich(id: "HOF",             name: "Hof",            icon: "tree"),
                Betriebsbereich(id: "VERWALTUNG",      name: "Verwaltung",     icon: "folder"),
            ]
        ),

        Branche(
            id: "unternehmen",
            name: "Groß-/Kleinunternehmen",
            icon: "building.2",
            produktgruppen: [
                Produktgruppe(id: "produktion",  name: "Produktion",  icon: "gearshape.2"),
                Produktgruppe(id: "handel",      name: "Handel",      icon: "cart"),
                Produktgruppe(id: "logistik",    name: "Logistik",    icon: "shippingbox"),
                Produktgruppe(id: "verwaltung",  name: "Verwaltung",  icon: "folder"),
            ],
            bereiche: [
                Betriebsbereich(id: "PRODUKTION",  name: "Produktion",  icon: "gearshape.2"),
                Betriebsbereich(id: "LAGER",       name: "Lager",       icon: "archivebox"),
                Betriebsbereich(id: "BUERO",       name: "Büro",        icon: "desktopcomputer"),
                Betriebsbereich(id: "VERSAND",     name: "Versand",     icon: "shippingbox"),
            ]
        ),
    ]
}
