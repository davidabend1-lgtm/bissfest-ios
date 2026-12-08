import Foundation

/// Ordnet einen frei formulierten Lebensmittelnamen ("Spaghetti mit Bolognese", "2 Spiegeleier",
/// "grilled chicken") einem Eintrag der eingebauten Liste zu. So kommen die Nährwerte je 100 g
/// aus geprüften Tabellenwerten statt aus der Schätzung eines kleinen Sprachmodells.
public enum FoodMatcher {
    /// Deutsches Schlüsselwort (klein, ohne Umlaute) → Name in `FoodCatalog`. Reihenfolge = Vorrang:
    /// Gerichte vor Zutaten, Zusammensetzungen vor ihren Teilen ("Kartoffelsalat" vor "Salat").
    /// Ein Wort passt, wenn es mit dem Schlüsselwort endet (deutsche Zusammensetzungen: "Rinderhack"
    /// endet auf "hack"), auch mit Plural-Endung. Kurze Schlüsselwörter (≤ 3 Zeichen) nur als ganzes Wort.
    static let rules: [(String, String)] = [
        // Gerichte
        ("bolognese", "Spaghetti Bolognese"), ("lasagne", "Lasagne"), ("lasagna", "Lasagne"),
        ("spatzle", "Käsespätzle"), ("risotto", "Risotto"), ("bratreis", "Gebratener Reis"),
        ("gebratener reis", "Gebratener Reis"), ("fried rice", "Gebratener Reis"),
        ("sushi", "Sushi"), ("maki", "Sushi"), ("chili", "Chili con Carne"), ("curry", "Curry mit Reis"),
        ("ramen", "Ramen"), ("pho", "Ramen"), ("nudelsuppe", "Ramen"),
        ("eintopf", "Eintopf"), ("suppe", "Suppe"), ("soup", "Suppe"),
        ("kartoffelsalat", "Kartoffelsalat"), ("nudelsalat", "Kartoffelsalat"), ("bratkartoffel", "Bratkartoffeln"),
        ("kartoffelbrei", "Kartoffelpüree"), ("puree", "Kartoffelpüree"), ("stampf", "Kartoffelpüree"),
        ("pommes", "Pommes frites"), ("fritten", "Pommes frites"), ("fries", "Pommes frites"),
        ("burger", "Hamburger"),
        ("salamipizza", "Pizza Salami"), ("pizza salami", "Pizza Salami"), ("pizza", "Pizza Margherita"),
        ("gyros", "Gyros"), ("doner", "Döner im Brot"), ("kebab", "Döner im Brot"), ("durum", "Wrap"), ("wrap", "Wrap"),
        ("gebratene nudeln", "Gebratene Nudeln"), ("bratnudel", "Gebratene Nudeln"), ("pad thai", "Gebratene Nudeln"),
        ("bami", "Gebratene Nudeln"), ("yakisoba", "Gebratene Nudeln"), ("nasi goreng", "Gebratener Reis"),
        ("maultasche", "Maultaschen"), ("ravioli", "Ravioli"), ("tortellini", "Ravioli"), ("gnocchi", "Gnocchi"),
        ("knodel", "Kartoffelknödel"), ("kloss", "Kartoffelknödel"), ("milchreis", "Milchreis"),
        ("quiche", "Quiche"), ("flammkuchen", "Flammkuchen"), ("bowl", "Bowl mit Reis und Gemüse"), ("poke", "Bowl mit Reis und Gemüse"),
        ("ofengemuse", "Ofengemüse"), ("susskartoffel", "Süßkartoffel, gebacken"), ("sweet potato", "Süßkartoffel, gebacken"),
        ("reiswaffel", "Reiswaffel"),
        ("currywurst", "Currywurst mit Sauce"), ("bratwurst", "Bratwurst"), ("wurstchen", "Bratwurst"),
        ("schnitzel", "Schnitzel, paniert"), ("frikadelle", "Frikadelle"), ("bulette", "Frikadelle"),
        ("fleischpflanzerl", "Frikadelle"), ("hackballchen", "Frikadelle"),
        ("nugget", "Chicken Nuggets"), ("fischstabchen", "Fischstäbchen"),
        ("sandwich", "Belegtes Brötchen"), ("belegtes", "Belegtes Brötchen"),
        ("pfannkuchen", "Pfannkuchen"), ("crepe", "Pfannkuchen"), ("pancake", "Pfannkuchen"),
        ("eierkuchen", "Pfannkuchen"), ("waffel", "Waffel"),
        // Fleisch, Fisch, Eier
        ("hackfleisch", "Rinderhack, gebraten"), ("hack", "Rinderhack, gebraten"), ("steak", "Rinderhack, gebraten"),
        ("rindfleisch", "Rinderhack, gebraten"), ("braten", "Schweinebraten"), ("schweinefleisch", "Schweinebraten"),
        ("schenkel", "Hähnchenschenkel"), ("keule", "Hähnchenschenkel"), ("hahnchenbrust", "Hähnchenbrust, gebraten"),
        ("hahnchen", "Hähnchenbrust, gebraten"), ("huhn", "Hähnchenbrust, gebraten"), ("chicken", "Hähnchenbrust, gebraten"),
        ("pute", "Hähnchenbrust, gebraten"), ("putenbrust", "Hähnchenbrust, gebraten"),
        ("lachs", "Lachs, gebraten"), ("thunfisch", "Thunfisch im eigenen Saft"), ("garnele", "Garnelen"),
        ("shrimp", "Garnelen"), ("krabbe", "Garnelen"), ("fisch", "Lachs, gebraten"), ("fischfilet", "Lachs, gebraten"),
        ("leberwurst", "Leberwurst"), ("schinken", "Schinken"), ("salami", "Salami"), ("speck", "Speck, gebraten"), ("bacon", "Speck, gebraten"),
        ("spiegelei", "Spiegelei"), ("ruhrei", "Rührei"), ("omelett", "Rührei"), ("omelette", "Rührei"),
        ("frühstucksei", "Ei, gekocht"), ("ei", "Ei, gekocht"), ("egg", "Ei, gekocht"),
        // Pflanzliches Eiweiß
        ("tofu", "Tofu natur"), ("linse", "Linsen, gekocht"), ("dal", "Linsen, gekocht"),
        ("kichererbse", "Kichererbsen, gekocht"), ("hummus", "Kichererbsen, gekocht"), ("falafel", "Kichererbsen, gekocht"),
        ("bohne", "Kichererbsen, gekocht"), ("edamame", "Edamame"),
        // Beilagen
        ("vollkornnudel", "Vollkornnudeln, gekocht"), ("vollkornpasta", "Vollkornnudeln, gekocht"),
        ("quinoa", "Quinoa, gekocht"), ("couscous", "Couscous, gekocht"), ("bulgur", "Couscous, gekocht"),
        ("spaghetti", "Nudeln, gekocht"), ("nudel", "Nudeln, gekocht"), ("pasta", "Nudeln, gekocht"),
        ("penne", "Nudeln, gekocht"), ("tagliatelle", "Nudeln, gekocht"), ("fusilli", "Nudeln, gekocht"),
        ("reis", "Reis, gekocht"), ("rice", "Reis, gekocht"),
        ("kartoffel", "Kartoffeln, gekocht"), ("potato", "Kartoffeln, gekocht"),
        // Brot, Frühstück
        ("vollkornbrotchen", "Vollkornbrötchen"), ("laugenbrotchen", "Brezel"), ("knackebrot", "Knäckebrot"),
        ("bagel", "Bagel"), ("proteinriegel", "Proteinriegel"), ("toast", "Toastbrot"), ("brezel", "Brezel"), ("breze", "Brezel"), ("croissant", "Croissant"),
        ("brotchen", "Brötchen, Weizen"), ("semmel", "Brötchen, Weizen"), ("schrippe", "Brötchen, Weizen"),
        ("baguette", "Brötchen, Weizen"), ("brot", "Vollkornbrot"), ("bread", "Vollkornbrot"),
        ("riegel", "Müsliriegel"), ("haferbrei", "Haferflocken"), ("porridge", "Haferflocken"),
        ("haferflocke", "Haferflocken"), ("oatmeal", "Haferflocken"), ("musli", "Müsli ohne Zucker"),
        ("granola", "Müsli ohne Zucker"), ("cornflakes", "Müsli ohne Zucker"),
        ("nutella", "Nuss-Nougat-Creme"), ("nougat", "Nuss-Nougat-Creme"), ("erdnussbutter", "Erdnussbutter"),
        ("marmelade", "Marmelade"), ("konfiture", "Marmelade"), ("honig", "Honig"),
        // Milchprodukte
        ("huttenkase", "Hüttenkäse"), ("cottage", "Hüttenkäse"), ("parmesan", "Parmesan"), ("camembert", "Camembert"),
        ("brie", "Camembert"),
        ("skyr", "Skyr natur"), ("quark", "Magerquark"), ("joghurt", "Joghurt, 3,5 %"), ("yogurt", "Joghurt, 3,5 %"),
        ("mozzarella", "Mozzarella"), ("feta", "Feta"), ("schafskase", "Feta"), ("frischkase", "Frischkäse"),
        ("kase", "Gouda, 45 %"), ("cheese", "Gouda, 45 %"), ("butter", "Butter"),
        // Süßes und Snacks
        ("kasekuchen", "Käsekuchen"), ("cheesecake", "Käsekuchen"), ("strudel", "Apfelstrudel"), ("tiramisu", "Tiramisu"),
        ("lebkuchen", "Lebkuchen"), ("stollen", "Christstollen"), ("platzchen", "Kekse"),
        ("schokolade", "Zartbitterschokolade 70 %"), ("torte", "Torte"), ("muffin", "Muffin"), ("cupcake", "Muffin"),
        ("donut", "Donut"), ("krapfen", "Donut"), ("berliner", "Donut"), ("kuchen", "Kuchen"), ("cake", "Kuchen"),
        ("keks", "Kekse"), ("cookie", "Kekse"), ("eiscreme", "Eis"), ("speiseeis", "Eis"), ("eis", "Eis"),
        ("pudding", "Pudding"), ("chips", "Chips"), ("popcorn", "Popcorn, gesüßt"), ("gummibarchen", "Gummibärchen"),
        ("fruchtgummi", "Gummibärchen"),
        // Gemüse und Salat
        ("dressing", "Salatdressing (Essig-Öl)"), ("mayonnaise", "Mayonnaise"), ("mayo", "Mayonnaise"),
        ("ketchup", "Ketchup"), ("olivenol", "Olivenöl"), ("ol", "Olivenöl"),
        ("olive", "Oliven"), ("pesto", "Pesto"),
        ("zwiebel", "Zwiebel"), ("onion", "Zwiebel"), ("kurbis", "Kürbis, gegart"), ("pumpkin", "Kürbis, gegart"),
        ("salat", "Salat mit Gemüse"), ("salad", "Salat mit Gemüse"),
        ("spinat", "Spinat"), ("paprika", "Paprika, rot"), ("gurke", "Gurke"), ("tomate", "Tomate"),
        ("tomato", "Tomate"), ("karotte", "Karotte"), ("mohre", "Karotte"), ("rubli", "Karotte"),
        ("mais", "Mais"), ("champignon", "Champignons, gebraten"), ("pilz", "Champignons, gebraten"),
        ("avocado", "Avocado"), ("guacamole", "Avocado"),
        ("brokkoli", "Gemüse, gedünstet"), ("broccoli", "Gemüse, gedünstet"), ("zucchini", "Gemüse, gedünstet"),
        ("blumenkohl", "Gemüse, gedünstet"), ("erbse", "Gemüse, gedünstet"), ("gemuse", "Gemüse, gedünstet"),
        ("vegetable", "Gemüse, gedünstet"),
        // Obst
        ("granatapfelkern", "Granatapfel"), ("granatapfel", "Granatapfel"), ("pflaume", "Pflaumen"), ("zwetschge", "Pflaumen"), ("aprikose", "Aprikose"),
        ("marille", "Aprikose"), ("dattel", "Datteln, getrocknet"), ("rosine", "Rosinen"), ("chiasamen", "Chiasamen"),
        ("chia", "Chiasamen"), ("leinsamen", "Chiasamen"),
        ("apfelschorle", "Apfelschorle"), ("schorle", "Apfelschorle"), ("orangensaft", "Orangensaft"),
        ("saft", "Orangensaft"), ("smoothie", "Smoothie"),
        ("erdbeere", "Erdbeeren"), ("strawberr", "Erdbeeren"), ("beere", "Beeren, gemischt"), ("berry", "Beeren, gemischt"),
        ("mandarine", "Mandarine"), ("clementine", "Mandarine"), ("orange", "Orange"), ("apfelsine", "Orange"),
        ("ananas", "Ananas"), ("melone", "Wassermelone"), ("pfirsich", "Pfirsich"), ("nektarine", "Pfirsich"),
        ("kirsche", "Kirschen"), ("kiwi", "Kiwi"), ("traube", "Weintrauben"), ("birne", "Birne"),
        ("mango", "Mango"), ("banane", "Banane"), ("banana", "Banane"), ("apfel", "Apfel"), ("apple", "Apfel"),
        ("nuss", "Nüsse, gemischt"), ("mandel", "Nüsse, gemischt"), ("cashew", "Nüsse, gemischt"),
        // Getränke
        ("saure sahne", "Schmand"), ("schmand", "Schmand"), ("sahne", "Schlagsahne"),
        ("gluhwein", "Glühwein"), ("hafermilch", "Hafermilch"), ("haferdrink", "Hafermilch"), ("kakao", "Kakao"),
        ("hot chocolate", "Kakao"), ("mineralwasser", "Mineralwasser"), ("sprudel", "Mineralwasser"), ("wasser", "Mineralwasser"),
        ("water", "Mineralwasser"),
        ("latte macchiato", "Latte macchiato"), ("macchiato", "Latte macchiato"), ("cappuccino", "Cappuccino"),
        ("milchkaffee", "Cappuccino"), ("flat white", "Cappuccino"), ("espresso", "Kaffee, schwarz"),
        ("kaffee", "Kaffee, schwarz"), ("coffee", "Kaffee, schwarz"), ("tee", "Tee"), ("tea", "Tee"),
        ("cola", "Cola"), ("limonade", "Cola"), ("proteinshake", "Proteinshake"), ("eiweissshake", "Proteinshake"),
        ("shake", "Proteinshake"), ("milch", "Milch, 1,5 %"), ("milk", "Milch, 1,5 %"),
        ("bier", "Bier"), ("beer", "Bier"), ("wein", "Wein, trocken"), ("wine", "Wein, trocken"),
    ]

    /// Wörter, die nur die Zubereitung oder Menge beschreiben und nie selbst ein Lebensmittel bestimmen.
    static let preparationPrefixes = ["gebrat", "gekoch", "gedunst", "gegrill", "panier", "frittier", "gebacken",
                                      "gerost", "gedampf", "geschmor", "uberbacken", "grilled", "fried", "boiled"]
    static let fillerWords: Set<String> = ["mit", "und", "ohne", "natur", "dazu", "roh", "frisch", "klein", "gross",
                                           "halb", "halbe", "ein", "eine", "zwei", "drei", "stuck", "portion", "with", "and"]

    /// Klein, ohne Akzente/Umlaute, Satzzeichen und Zahlen als Leerzeichen.
    public static func normalize(_ text: String) -> String {
        let folded = text.replacingOccurrences(of: "ß", with: "ss")
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "de_DE"))
            .lowercased()
        let cleaned = folded.map { $0.isLetter ? $0 : " " }
        return String(cleaned).split(separator: " ").joined(separator: " ")
    }

    /// Passt das Wort zum Schlüsselwort (Ende einer Zusammensetzung, auch mit Plural-Endung)?
    static func wordMatches(_ word: Substring, _ keyword: String) -> Bool {
        if keyword.count <= 3 {
            if word == keyword || word == keyword + "er" || word == keyword + "s" || word == keyword + "n" { return true }
            // Längere Zusammensetzungen wie "Vanilleeis" oder "Pfefferminztee", aber nicht "Reis" oder "Preis".
            return keyword.count == 3 && word.count >= 6 && word.hasSuffix(keyword)
                && word.dropLast(keyword.count).last != "r"
        }
        for drop in 0...2 where word.count - drop >= keyword.count {
            if word.dropLast(drop).hasSuffix(keyword) { return true }
        }
        return false
    }

    public static func match(_ name: String) -> CatalogFood? {
        let n = normalize(name)
        guard !n.isEmpty else { return nil }
        if let exact = FoodCatalog.all.first(where: {
            normalize($0.name) == n || normalize($0.name.components(separatedBy: ",")[0]) == n
        }) {
            return exact
        }
        let words = n.split(separator: " ").filter { word in
            !fillerWords.contains(String(word)) && !preparationPrefixes.contains { word.hasPrefix($0) }
        }
        for (keyword, target) in rules {
            let normalizedKeyword = normalize(keyword)
            let hit = normalizedKeyword.contains(" ")
                ? (" " + n + " ").contains(" " + normalizedKeyword + " ")
                : words.contains { wordMatches($0, normalizedKeyword) }
            if hit { return FoodCatalog.all.first { $0.name == target } }
        }
        return nil
    }
}
