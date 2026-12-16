import Foundation

struct MetricInfo {
    enum Unit { case ratio, degrees, millimeters, percent, index }

    let name: String
    let explanation: String
    let strength: String
    let tooLow: String
    let tooHigh: String
    let tips: [String]
    /// Points qu'on peut raisonnablement gagner sur ce critère sans chirurgie (pour le score « potentiel »).
    let gain: Double
    let unit: Unit

    var improvable: Bool { gain >= 5 }

    func format(_ v: Double) -> String {
        switch unit {
        case .ratio: return String(format: "%.2f", v)
        case .degrees: return String(format: "%.1f°", v)
        case .millimeters: return String(format: "%+.1f mm", v)
        case .percent: return String(format: "%.1f %%", v * 100)
        case .index: return String(format: "%.1f", v * 1000)
        }
    }
}

enum MetricCatalog {
    static func info(for id: MetricID) -> MetricInfo {
        switch id {

        // MARK: Harmonie
        case .symmetry:
            return MetricInfo(
                name: "Symétrie",
                explanation: "Écart moyen entre les moitiés gauche et droite du visage (yeux, sourcils, nez, coins de la bouche, contour de la mâchoire), rapporté à l'écart entre tes pupilles. Plus c'est bas, plus le visage est symétrique.",
                strength: "Ton visage est très équilibré entre gauche et droite. C'est un des marqueurs d'harmonie les plus forts.",
                tooLow: "",
                tooHigh: "L'asymétrie mesurée est plus marquée que la moyenne. Une partie vient souvent de la posture, d'une mastication d'un seul côté ou de l'expression au moment du scan.",
                tips: [
                    "Mâche des deux côtés, pas toujours du même.",
                    "Évite de dormir toujours sur la même joue (sur le dos, ou alterne).",
                    "Garde la tête dans l'axe : pas penchée sur le téléphone ou sur une épaule.",
                    "Une raie ou une coupe asymétrique peut rééquilibrer visuellement le visage.",
                    "Refais un scan bien de face : 2–3° de rotation suffisent à fausser ce critère."
                ],
                gain: 4, unit: .percent)

        case .thirds:
            return MetricInfo(
                name: "Tiers du visage",
                explanation: "Rapport entre le tiers inférieur (base du nez → menton) et le tiers moyen (sourcils → base du nez). Les canons classiques visent environ 1:1.",
                strength: "Tes tiers moyen et inférieur sont bien proportionnés : le visage paraît équilibré verticalement.",
                tooLow: "Ton tiers inférieur est court par rapport au tiers moyen : le bas du visage paraît compact.",
                tooHigh: "Ton tiers inférieur est long par rapport au tiers moyen : le bas du visage domine.",
                tips: [
                    "Bas du visage court : une barbe un peu plus longue au menton (bouc, barbe carrée) l'allonge visuellement.",
                    "Bas du visage long : barbe courte et pleine sur les joues, garder le menton court.",
                    "Une coupe avec un peu de volume en haut équilibre un bas de visage marqué ; une frange courte fait l'inverse.",
                    "Critère surtout osseux : on joue sur le style plutôt que sur la structure."
                ],
                gain: 0, unit: .ratio)

        case .lowerThird:
            return MetricInfo(
                name: "Bas du visage",
                explanation: "Dans le tiers inférieur, rapport entre la hauteur lèvre inférieure + menton et la hauteur lèvre supérieure (base du nez → bouche). L'idéal classique est autour de 2:1.",
                strength: "La répartition lèvre supérieure / menton est harmonieuse.",
                tooLow: "Ton menton paraît court par rapport à la lèvre supérieure.",
                tooHigh: "Ton menton paraît haut par rapport à la lèvre supérieure.",
                tips: [
                    "Menton court : une barbe ou un bouc qui descend un peu sous le menton allonge cette zone.",
                    "Lèvre supérieure longue : une moustache courte et nette réduit visuellement la distance.",
                    "Posture de langue au palais et menton rentré aident l'ensemble du bas du visage à paraître plus tonique."
                ],
                gain: 0, unit: .ratio)

        case .fwhr:
            return MetricInfo(
                name: "Ratio largeur / hauteur",
                explanation: "Largeur du visage au niveau des pommettes divisée par la hauteur du haut du visage (sourcils → lèvre supérieure). Un ratio élevé donne un visage plus large et plus « fort ».",
                strength: "Ton ratio largeur/hauteur est dans la zone considérée comme la plus harmonieuse.",
                tooLow: "Ton visage est plutôt étroit et long pour sa hauteur.",
                tooHigh: "Ton visage est plutôt large pour sa hauteur.",
                tips: [
                    "Visage étroit : coupe avec un peu de volume sur les côtés, éviter le dessus très haut ; barbe pleine sur les joues.",
                    "Visage large : côtés courts (dégradé), volume sur le dessus, barbe plus longue au menton qu'aux joues.",
                    "Un taux de masse grasse plus bas affine le bas des joues et fait ressortir les pommettes."
                ],
                gain: 3, unit: .ratio)

        // MARK: Yeux
        case .canthalTilt:
            return MetricInfo(
                name: "Inclinaison des yeux",
                explanation: "Angle entre le coin intérieur et le coin extérieur de l'œil (canthal tilt). Positif = coin extérieur plus haut que l'intérieur, ce qui est en général jugé plus attirant.",
                strength: "Tes yeux ont une inclinaison positive : regard tonique et « en amande ».",
                tooLow: "L'inclinaison de tes yeux est neutre à négative (coin extérieur plus bas).",
                tooHigh: "Inclinaison très marquée vers le haut.",
                tips: [
                    "Critère surtout osseux, mais le sommeil et la tonicité des paupières jouent un peu.",
                    "Des sourcils légèrement remontés en queue (entretien de la queue du sourcil) relèvent le regard.",
                    "Des montures qui remontent vers l'extérieur compensent bien un tilt négatif.",
                    "Évite de te frotter les yeux : ça relâche la peau des paupières à long terme."
                ],
                gain: 2, unit: .degrees)

        case .eyeSpacing:
            return MetricInfo(
                name: "Écartement des yeux",
                explanation: "Distance entre les coins intérieurs des yeux divisée par la largeur d'un œil. La « règle des cinquièmes » vise environ 1 : l'espace entre les yeux égal à un œil.",
                strength: "L'écart entre tes yeux est proche de l'idéal des cinquièmes.",
                tooLow: "Tes yeux sont plutôt rapprochés.",
                tooHigh: "Tes yeux sont plutôt écartés.",
                tips: [
                    "Yeux rapprochés : dégage bien l'espace entre les sourcils, choisis des montures à pont fin et clair.",
                    "Yeux écartés : sourcils un peu plus fournis côté intérieur, montures à pont épais ou foncé.",
                    "Critère structurel : le style fait toute la différence."
                ],
                gain: 0, unit: .ratio)

        case .eyeShape:
            return MetricInfo(
                name: "Forme du regard",
                explanation: "Hauteur visible de l'œil divisée par sa largeur. Un œil plus allongé (rapport bas) donne le regard « hunter eyes », plus fréquent chez les hommes ; plus ouvert chez les femmes.",
                strength: "La forme de tes yeux est dans la zone la plus valorisée pour ton profil.",
                tooLow: "Ton regard paraît fermé ou fatigué (yeux très plissés au scan ?).",
                tooHigh: "Tes yeux paraissent très ouverts / ronds.",
                tips: [
                    "Dors 8 h : les paupières gonflées et les cernes changent beaucoup ce critère.",
                    "Moins de sel et d'écrans le soir : moins de poches au réveil.",
                    "Compresses froides ou crème contour des yeux à la caféine le matin.",
                    "Lunettes de soleil dehors : moins de plissement des yeux, moins de rides à long terme."
                ],
                gain: 5, unit: .ratio)

        // MARK: Mâchoire
        case .jawRatio:
            return MetricInfo(
                name: "Largeur de mâchoire",
                explanation: "Largeur du visage au niveau de la bouche (angle de la mâchoire) divisée par la largeur aux pommettes. Une mâchoire large et carrée est un trait de masculinité, une mâchoire plus fine de féminité.",
                strength: "Ta mâchoire a une largeur très harmonieuse par rapport à tes pommettes.",
                tooLow: "Ta mâchoire est étroite par rapport à tes pommettes.",
                tooHigh: "Ta mâchoire est large par rapport à tes pommettes.",
                tips: [
                    "Baisser progressivement le taux de masse grasse (si tu en as en trop) révèle l'angle de la mâchoire : c'est le levier n°1.",
                    "Mâchoire étroite : une barbe courte et dense sur les angles l'élargit visuellement.",
                    "Mâchoire large : coupe avec volume en haut pour équilibrer.",
                    "Mastication (chewing-gum sans sucre) avec modération ; arrête si la mâchoire fait mal ou claque."
                ],
                gain: 4, unit: .ratio)

        case .jawAngle:
            return MetricInfo(
                name: "Ligne de mâchoire",
                explanation: "Pente de la ligne qui part du menton vers l'angle de la mâchoire, mesurée en 3D sur le maillage Face ID. Une ligne plus horizontale = mâchoire plus dessinée et cou bien séparé du visage.",
                strength: "Ta ligne de mâchoire est nette et bien dessinée.",
                tooLow: "Ligne de mâchoire très horizontale.",
                tooHigh: "Ta ligne de mâchoire descend en pente : la séparation visage/cou est moins nette.",
                tips: [
                    "Le taux de masse grasse est le facteur principal : un léger déficit calorique progressif + protéines + musculation, sans régime extrême.",
                    "Posture : tête au-dessus des épaules, menton légèrement rentré (évite la « tête en avant » sur les écrans).",
                    "Langue posée contre le palais au repos (mewing) : améliore surtout la posture du menton ; les effets sur l'os chez l'adulte ne sont pas prouvés.",
                    "Hydratation et moins de sel : moins de rétention d'eau au visage.",
                    "Barbe : un contour net sous la mâchoire dessine la ligne."
                ],
                gain: 10, unit: .degrees)

        // MARK: Profil
        case .chinProjection:
            return MetricInfo(
                name: "Projection du menton",
                explanation: "Avancée du menton par rapport à la racine du nez (verticale de nasion), mesurée en 3D. Proche de 0 mm = menton bien projeté ; très négatif = menton fuyant.",
                strength: "Ton menton est bien projeté : profil fort et équilibré.",
                tooLow: "Ton menton est en retrait (profil un peu fuyant).",
                tooHigh: "Ton menton est très avancé.",
                tips: [
                    "La posture du cou change beaucoup ce critère : une tête projetée en avant fait reculer le menton.",
                    "Langue au palais, lèvres fermées, respiration par le nez au repos.",
                    "Menton en retrait : un bouc ou une barbe plus longue au menton le projette visuellement.",
                    "Pour un vrai décalage osseux, seul un orthodontiste ou un chirurgien maxillo-facial peut évaluer, à l'âge adulte."
                ],
                gain: 4, unit: .millimeters)

        case .eLine:
            return MetricInfo(
                name: "Ligne esthétique (E-line)",
                explanation: "Distance entre ta lèvre inférieure et la ligne qui relie le bout du nez au menton (ligne de Ricketts). Idéalement la lèvre est juste derrière la ligne, de 0 à 4 mm.",
                strength: "Tes lèvres sont parfaitement placées par rapport à ton nez et ton menton.",
                tooLow: "Tes lèvres sont en retrait par rapport au nez et au menton (profil plutôt concave).",
                tooHigh: "Tes lèvres dépassent la ligne nez–menton (profil convexe ou menton en retrait).",
                tips: [
                    "Ce critère dépend surtout du menton et du nez autour des lèvres.",
                    "Garde les lèvres détendues et fermées pendant le scan, sans les pincer.",
                    "Un menton mieux projeté (posture, barbe) améliore aussi ce critère.",
                    "Les différences d'origine ethnique sont normales ici : la norme utilisée est une moyenne."
                ],
                gain: 2, unit: .millimeters)

        case .noseProjection:
            return MetricInfo(
                name: "Projection du nez",
                explanation: "Avancée du bout du nez divisée par la longueur du nez (adaptation du ratio de Goode), mesurée en 3D.",
                strength: "Ton nez a une projection harmonieuse par rapport à sa longueur.",
                tooLow: "Ton nez est peu projeté par rapport à sa longueur.",
                tooHigh: "Ton nez est très projeté par rapport à sa longueur.",
                tips: [
                    "Critère structurel. Une barbe ou un menton mieux projeté rééquilibre visuellement un nez fort.",
                    "Les lunettes à pont haut ou bas changent la perception de la longueur du nez.",
                    "Sur les photos, un léger angle de trois-quarts est plus flatteur qu'un profil strict."
                ],
                gain: 0, unit: .ratio)

        // MARK: Traits
        case .noseWidth:
            return MetricInfo(
                name: "Largeur du nez",
                explanation: "Largeur des ailes du nez divisée par l'écart entre les coins intérieurs des yeux. L'idéal classique est autour de 1.",
                strength: "La largeur de ton nez est parfaitement proportionnée à tes yeux.",
                tooLow: "Ton nez est fin par rapport à l'écart entre tes yeux.",
                tooHigh: "Ton nez est large par rapport à l'écart entre tes yeux.",
                tips: [
                    "Critère structurel.",
                    "Nez large : une barbe pleine et une mâchoire dessinée réduisent sa place visuelle.",
                    "La peau du nez (pores, brillance) attire l'œil : un nettoyant doux et un soin matifiant aident."
                ],
                gain: 0, unit: .ratio)

        case .mouthWidth:
            return MetricInfo(
                name: "Largeur de la bouche",
                explanation: "Largeur de la bouche divisée par la largeur du nez. Les proportions classiques visent environ 1,5.",
                strength: "Ta bouche est très bien proportionnée par rapport à ton nez.",
                tooLow: "Ta bouche est étroite par rapport à ton nez.",
                tooHigh: "Ta bouche est large par rapport à ton nez.",
                tips: [
                    "Critère structurel.",
                    "Bouche étroite : une moustache courte et nette élargit visuellement la zone.",
                    "Des lèvres hydratées et sans gerçures ont toujours l'air mieux dessinées."
                ],
                gain: 0, unit: .ratio)

        case .lipRatio:
            return MetricInfo(
                name: "Équilibre des lèvres",
                explanation: "Hauteur de la lèvre inférieure divisée par la hauteur de la lèvre supérieure. L'idéal classique est autour de 1,6.",
                strength: "Tes lèvres sont bien équilibrées entre le haut et le bas.",
                tooLow: "Ta lèvre supérieure est presque aussi épaisse (ou plus) que l'inférieure.",
                tooHigh: "Ta lèvre inférieure est beaucoup plus épaisse que la supérieure.",
                tips: [
                    "Baume à lèvres (avec SPF dehors) : des lèvres hydratées sont plus pleines et mieux définies.",
                    "Bois suffisamment : les lèvres sèches perdent du volume.",
                    "Évite de te mordre ou de lécher les lèvres."
                ],
                gain: 3, unit: .ratio)

        // MARK: Peau
        case .skinTexture:
            return MetricInfo(
                name: "Grain de peau",
                explanation: "Quantité de micro-relief (pores, petits boutons, rugosité) mesurée sur les joues, le front et le menton. Plus c'est bas, plus la peau est lisse. Sensible à l'éclairage.",
                strength: "Ta peau a un grain lisse et régulier.",
                tooLow: "",
                tooHigh: "On détecte pas mal de micro-relief : pores visibles, petits boutons ou peau un peu rugueuse.",
                tips: [
                    "Nettoyant doux matin et soir (pas de savon décapant ni de gommage agressif).",
                    "Hydratant léger non comédogène, même si tu as la peau grasse.",
                    "Niacinamide ou acide salicylique (BHA) quelques fois par semaine pour les pores.",
                    "Ne perce pas les boutons : ça laisse des marques qui durent des mois.",
                    "Acné qui persiste : un pharmacien ou un dermatologue peut te proposer un traitement efficace.",
                    "Change ta taie d'oreiller souvent et nettoie l'écran de ton téléphone."
                ],
                gain: 22, unit: .index)

        case .skinClarity:
            return MetricInfo(
                name: "Clarté (rougeurs)",
                explanation: "Variabilité des rougeurs sur la peau : boutons enflammés, marques rouges, irritations. Plus c'est bas, plus le teint est net.",
                strength: "Peu de rougeurs : ton teint est net.",
                tooLow: "",
                tooHigh: "On détecte des zones rouges ou des marques (boutons, irritations, marques post-acné).",
                tips: [
                    "Crème solaire SPF 30+ tous les jours : les marques rouges et brunes disparaissent beaucoup plus vite.",
                    "Niacinamide ou soin à l'acide azélaïque pour les rougeurs et marques.",
                    "Après le rasage : lame propre, dans le sens du poil, baume apaisant.",
                    "Évite l'eau trop chaude sur le visage.",
                    "Rougeurs persistantes ou douloureuses : avis d'un pharmacien ou dermatologue."
                ],
                gain: 20, unit: .index)

        case .skinEvenness:
            return MetricInfo(
                name: "Uniformité du teint",
                explanation: "Différences de luminosité entre les zones du visage (taches, cernes, brillance, zones plus foncées). Plus c'est bas, plus le teint est uniforme. Très sensible à la lumière.",
                strength: "Ton teint est uniforme.",
                tooLow: "",
                tooHigh: "Ton teint est irrégulier : taches, brillance (zone T) ou différences de couleur entre les zones.",
                tips: [
                    "SPF quotidien : c'est la base contre les taches.",
                    "Peau qui brille : nettoyant doux + hydratant matifiant, papier matifiant dans la journée.",
                    "Vitamine C le matin pour un teint plus homogène.",
                    "Dormir assez et boire de l'eau : le teint terne vient souvent de là.",
                    "Pour comparer tes scans, scanne-toi toujours face à la même lumière (une fenêtre de jour, c'est idéal)."
                ],
                gain: 18, unit: .index)
        }
    }

    // MARK: Forme du visage

    static func shapeDescription(_ shape: FaceShape) -> String {
        switch shape {
        case .oval: return "Front et mâchoire de largeur proche, pommettes un peu plus larges, longueur modérée. C'est la forme la plus polyvalente : presque toutes les coupes fonctionnent."
        case .square: return "Mâchoire large et marquée, proche de la largeur des pommettes, visage pas très long. Très masculin, structure forte."
        case .round: return "Largeur et longueur proches, mâchoire douce. L'objectif est d'ajouter de la verticalité et des angles."
        case .oblong: return "Visage nettement plus long que large. L'objectif est d'ajouter de la largeur et de ne pas allonger encore."
        case .heart: return "Pommettes et haut du visage larges, menton fin. L'objectif est d'équilibrer le bas du visage."
        case .rectangle: return "Visage long avec une mâchoire large et angulaire. Structure forte, on évite d'allonger encore."
        }
    }

    static func haircuts(_ shape: FaceShape, sex: FacetSex) -> [String] {
        switch (shape, sex) {
        case (.oval, .male): return ["Quiff ou pompadour", "Crop texturé (French crop)", "Undercut avec dessus coiffé en arrière", "Barbe de 3 jours"]
        case (.oval, .female): return ["Carré long (lob)", "Longueurs dégradées", "Frange rideau", "Presque tout fonctionne"]
        case (.square, .male): return ["Buzz cut / crew cut", "Côtés courts et dessus texturé", "Coiffé sur le côté", "Barbe courte et nette qui suit la mâchoire"]
        case (.square, .female): return ["Longueurs souples avec des vagues", "Dégradé qui démarre sous le menton", "Frange longue effilée", "Éviter le carré droit à la mâchoire"]
        case (.round, .male): return ["Pompadour ou quiff (hauteur)", "Côtés très courts (skin fade)", "Raie sur le côté", "Barbe plus longue au menton qu'aux joues"]
        case (.round, .female): return ["Longueurs sous les épaules", "Raie sur le côté", "Volume sur le dessus", "Éviter le carré court et rond"]
        case (.oblong, .male): return ["Frange ou crop texturé vers l'avant", "Côtés pas trop courts", "Éviter les coupes très hautes", "Barbe pleine sur les joues"]
        case (.oblong, .female): return ["Frange droite ou rideau", "Carré au niveau du menton", "Volume sur les côtés", "Éviter les longueurs très raides"]
        case (.heart, .male): return ["Mèche moyenne sur le front", "Côtés un peu plus longs", "Barbe plus fournie au menton", "Éviter les côtés rasés + dessus très volumineux"]
        case (.heart, .female): return ["Carré long avec volume en bas", "Frange balayée", "Ondulations à partir du menton", "Éviter le volume au sommet"]
        case (.rectangle, .male): return ["Crop texturé avec frange", "Côtés moyens (pas de skin fade)", "Coiffé en arrière souple", "Barbe pleine sur les côtés"]
        case (.rectangle, .female): return ["Frange (droite ou rideau)", "Volume sur les côtés", "Ondulations", "Éviter les longueurs plates très longues"]
        }
    }
}
