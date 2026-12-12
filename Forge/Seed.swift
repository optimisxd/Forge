import Foundation
import SwiftData

enum Seed {
    typealias Def = (String, MuscleGroup, Equipment, String)

    static let exercises: [Def] = [
        // Pectoraux
        ("Développé couché", .chest, .barbell, "Omoplates serrées, barre au bas des pecs, pieds ancrés au sol."),
        ("Développé incliné barre", .chest, .barbell, "Banc à 30°, descends vers le haut des pecs, coudes à ~45°."),
        ("Développé couché haltères", .chest, .dumbbell, "Amplitude complète, rapproche les haltères en haut sans les cogner."),
        ("Développé incliné haltères", .chest, .dumbbell, "Banc 30–45°, contrôle la descente, étirement en bas."),
        ("Développé décliné", .chest, .barbell, "Banc décliné, barre vers le bas des pecs."),
        ("Développé machine", .chest, .machine, "Règle le siège pour que les poignées soient au milieu des pecs."),
        ("Écarté haltères", .chest, .dumbbell, "Coudes légèrement fléchis, ouvre en arc, sens l'étirement."),
        ("Écarté poulie vis-à-vis", .chest, .cable, "Buste légèrement penché, ramène les mains devant toi en arc."),
        ("Pec deck", .chest, .machine, "Serre les pecs en fin de mouvement, 1 s de contraction."),
        ("Pompes", .chest, .bodyweight, "Corps gainé, poitrine jusqu'au sol, coudes à 45°."),
        ("Dips pectoraux", .chest, .bodyweight, "Buste penché en avant, descends jusqu'à l'étirement des pecs."),

        // Dos
        ("Tractions pronation", .back, .bodyweight, "Prise large, tire les coudes vers les hanches, menton au-dessus de la barre."),
        ("Tractions supination", .back, .bodyweight, "Prise serrée paumes vers toi, poitrine vers la barre."),
        ("Tirage vertical poulie", .back, .cable, "Tire la barre vers le haut des pecs, ne te balance pas."),
        ("Tirage horizontal poulie", .back, .cable, "Dos droit, tire vers le nombril, serre les omoplates."),
        ("Rowing barre", .back, .barbell, "Buste à ~45°, tire la barre vers le bas du ventre."),
        ("Rowing haltère unilatéral", .back, .dumbbell, "Appui sur le banc, tire le coude vers la hanche."),
        ("Rowing T-bar", .back, .barbell, "Dos neutre, tire vers la poitrine basse."),
        ("Rowing machine", .back, .machine, "Poitrine contre l'appui, tire en serrant les omoplates."),
        ("Soulevé de terre", .back, .barbell, "Barre contre les tibias, dos neutre, pousse le sol avec les jambes."),
        ("Pull-over poulie", .back, .cable, "Bras quasi tendus, ramène la barre vers les cuisses."),
        ("Shrugs haltères", .back, .dumbbell, "Monte les épaules vers les oreilles, pause en haut."),
        ("Hyperextensions", .back, .bodyweight, "Bascule depuis les hanches, remonte jusqu'à l'alignement."),

        // Épaules
        ("Développé militaire", .shoulders, .barbell, "Debout, fessiers serrés, barre au-dessus de la tête en ligne droite."),
        ("Développé haltères assis", .shoulders, .dumbbell, "Dos contre le dossier, descends jusqu'aux oreilles."),
        ("Arnold press", .shoulders, .dumbbell, "Rotation des paumes pendant la montée."),
        ("Élévations latérales", .shoulders, .dumbbell, "Coudes légèrement fléchis, monte jusqu'à hauteur d'épaule."),
        ("Élévations latérales poulie", .shoulders, .cable, "Unilatéral, câble derrière toi, tension constante."),
        ("Élévations frontales", .shoulders, .dumbbell, "Monte devant toi jusqu'aux yeux, sans élan."),
        ("Oiseau haltères", .shoulders, .dumbbell, "Buste penché, ouvre les bras sur les côtés, arrière d'épaule."),
        ("Reverse pec deck", .shoulders, .machine, "Ouvre les bras en arrière, serre les deltoïdes postérieurs."),
        ("Face pull", .shoulders, .cable, "Corde à hauteur des yeux, tire vers le visage en écartant les mains."),
        ("Rowing menton", .shoulders, .barbell, "Prise moyenne, monte les coudes jusqu'aux épaules."),

        // Biceps
        ("Curl barre", .biceps, .barbell, "Coudes fixes le long du corps, pas d'élan."),
        ("Curl barre EZ", .biceps, .barbell, "Prise semi-supination, plus doux pour les poignets."),
        ("Curl haltères", .biceps, .dumbbell, "Supination en montant, descente contrôlée."),
        ("Curl marteau", .biceps, .dumbbell, "Prise neutre, travaille aussi le brachial."),
        ("Curl incliné", .biceps, .dumbbell, "Banc à 45°, bras en arrière pour l'étirement."),
        ("Curl pupitre", .biceps, .machine, "Bras sur le pupitre, extension presque complète."),
        ("Curl poulie", .biceps, .cable, "Tension constante, serre en haut."),
        ("Curl concentré", .biceps, .dumbbell, "Coude contre la cuisse, contraction maximale."),

        // Triceps
        ("Extension poulie corde", .triceps, .cable, "Coudes collés, écarte la corde en bas."),
        ("Extension poulie unilatérale", .triceps, .cable, "Un bras, verrouille le coude."),
        ("Barre au front", .triceps, .barbell, "Barre EZ vers le front, coudes pointés vers le plafond."),
        ("Extension nuque haltère", .triceps, .dumbbell, "Haltère derrière la tête, étirement long chef."),
        ("Développé couché prise serrée", .triceps, .barbell, "Mains largeur d'épaules, coudes près du corps."),
        ("Dips triceps", .triceps, .bodyweight, "Buste droit, coudes vers l'arrière."),
        ("Kickback", .triceps, .dumbbell, "Buste penché, bras parallèle au sol, tends l'avant-bras."),

        // Avant-bras
        ("Curl poignets", .forearms, .barbell, "Avant-bras sur les cuisses, flexion des poignets."),
        ("Reverse curl", .forearms, .barbell, "Prise pronation, curl lent."),
        ("Farmer walk", .forearms, .dumbbell, "Haltères lourds, marche droit, gainage. Poids = kg, reps = mètres."),

        // Quadriceps
        ("Squat barre", .quads, .barbell, "Barre sur les trapèzes, genoux dans l'axe des pieds, sous le parallèle."),
        ("Front squat", .quads, .barbell, "Barre sur les deltoïdes avant, buste très droit."),
        ("Squat Smith", .quads, .smith, "Pieds légèrement en avant, descente contrôlée."),
        ("Goblet squat", .quads, .dumbbell, "Haltère contre la poitrine, coudes entre les genoux."),
        ("Presse à cuisses", .quads, .machine, "Bas du dos collé, ne verrouille pas les genoux."),
        ("Hack squat", .quads, .machine, "Descends profond, pousse par les talons."),
        ("Fentes haltères", .quads, .dumbbell, "Grand pas, genou arrière proche du sol."),
        ("Fentes bulgares", .quads, .dumbbell, "Pied arrière sur le banc, buste légèrement penché."),
        ("Leg extension", .quads, .machine, "Contraction 1 s en haut, descente lente."),

        // Ischios
        ("Soulevé de terre roumain", .hamstrings, .barbell, "Jambes semi-tendues, hanches en arrière, barre le long des cuisses."),
        ("Leg curl allongé", .hamstrings, .machine, "Hanches collées au banc, ramène les talons aux fesses."),
        ("Leg curl assis", .hamstrings, .machine, "Cuisses bloquées, flexion complète."),
        ("Good morning", .hamstrings, .barbell, "Barre sur le dos, bascule le buste en gardant le dos neutre."),
        ("Nordic curl", .hamstrings, .bodyweight, "Chevilles bloquées, descends le plus lentement possible."),

        // Fessiers
        ("Hip thrust", .glutes, .barbell, "Dos sur le banc, pousse les hanches, serre les fessiers en haut."),
        ("Glute bridge", .glutes, .bodyweight, "Au sol, monte les hanches, pause en haut."),
        ("Abduction machine", .glutes, .machine, "Buste légèrement penché pour cibler le moyen fessier."),
        ("Kickback poulie", .glutes, .cable, "Jambe tendue vers l'arrière, sans cambrer."),
        ("Step-up", .glutes, .dumbbell, "Monte sur le banc en poussant par le talon."),

        // Mollets
        ("Mollets debout", .calves, .machine, "Amplitude complète, pause étirée en bas."),
        ("Mollets assis", .calves, .machine, "Cible le soléaire, montée explosive, descente lente."),
        ("Mollets à la presse", .calves, .machine, "Pointes de pieds sur le bas du plateau."),

        // Abdos
        ("Crunch", .abs, .bodyweight, "Enroule le buste, bas du dos au sol."),
        ("Crunch poulie", .abs, .cable, "À genoux, enroule le buste vers le sol."),
        ("Relevé de jambes suspendu", .abs, .bodyweight, "Suspendu, monte les jambes sans balancer."),
        ("Ab wheel", .abs, .bodyweight, "Gainage serré, roule loin sans cambrer."),
        ("Gainage", .abs, .bodyweight, "Planche sur les avant-bras. Reps = secondes."),
        ("Gainage latéral", .abs, .bodyweight, "Sur le côté, hanches hautes. Reps = secondes."),
        ("Russian twist", .abs, .bodyweight, "Pieds décollés, rotation du buste."),
        ("Mountain climbers", .abs, .bodyweight, "Position de pompe, genoux vers la poitrine rapidement."),

        // Cardio (poids = km, reps = minutes)
        ("Course à pied", .cardio, .other, "Distance en km, durée en minutes."),
        ("Vélo", .cardio, .other, "Distance en km, durée en minutes."),
        ("Rameur", .cardio, .machine, "Distance en km, durée en minutes."),
        ("Elliptique", .cardio, .machine, "Distance en km, durée en minutes."),
        ("Marche inclinée", .cardio, .machine, "Distance en km, durée en minutes."),
        ("Corde à sauter", .cardio, .other, "Durée en minutes."),
        ("Boxe / VR boxing", .cardio, .other, "Durée en minutes."),

        // Full body
        ("Kettlebell swing", .fullBody, .kettlebell, "Charnière de hanche explosive, bras relâchés."),
        ("Burpees", .fullBody, .bodyweight, "Pompe, saut, enchaîné sans pause."),
        ("Épaulé (clean)", .fullBody, .barbell, "Extension explosive, réception en front squat."),
        ("Thruster", .fullBody, .barbell, "Front squat enchaîné avec un développé."),

        // Ajouts Protocole 2
        ("Développé militaire haltères", .shoulders, .dumbbell, "Assis ou debout, haltères à hauteur d'oreilles, pousse au-dessus de la tête sans cambrer."),
        ("Extension triceps", .triceps, .cable, "Coudes fixes le long du corps, extension complète, contrôle la remontée."),
        ("Relevés de jambes", .abs, .bodyweight, "Allongé, mains sous les fesses, monte les jambes tendues sans décoller le bas du dos."),
        ("Shrugs barre", .back, .barbell, "Barre devant les cuisses, monte les épaules vers les oreilles, pause 1 s."),
        ("Curl haltères alterné", .biceps, .dumbbell, "Un bras après l'autre, supination en montant, pas d'élan."),
        ("Pompes déclinées", .chest, .bodyweight, "Pieds surélevés sur un banc, corps gainé, haut des pecs."),
        ("Curl poignet haltères", .forearms, .dumbbell, "Avant-bras posés, haltères légers, flexion des poignets sur toute l'amplitude."),
        ("Basket", .cardio, .other, "Séance de sport / basket. Note la durée en minutes."),
    ]

    static func seedIfNeeded(_ context: ModelContext) {
        let count = (try? context.fetchCount(FetchDescriptor<Exercise>())) ?? 0
        if count == 0 {
            for d in exercises {
                context.insert(Exercise(name: d.0, muscle: d.1, equipment: d.2, instructions: d.3))
            }
            try? context.save()
        }
        migrateV2(context)
        migrateV3()
    }

    /// v3 (Pro) : taille par défaut 1,98 m si non renseignée
    static func migrateV3() {
        let d = UserDefaults.standard
        guard !d.bool(forKey: "seed.v3") else { return }
        if d.double(forKey: Prefs.heightCm) <= 0 { d.set(198.0, forKey: Prefs.heightCm) }
        d.set(true, forKey: "seed.v3")
    }

    /// Ajoute les exercices par défaut manquants (sans doublons)
    static func restoreMissing(_ context: ModelContext) -> Int {
        let existing = Set(((try? context.fetch(FetchDescriptor<Exercise>())) ?? []).map(\.name))
        var added = 0
        for d in exercises where !existing.contains(d.0) {
            context.insert(Exercise(name: d.0, muscle: d.1, equipment: d.2, instructions: d.3))
            added += 1
        }
        try? context.save()
        return added
    }

    // MARK: - Protocole 2

    static let v2Key = "seed.protocol2"

    static func migrateV2(_ context: ModelContext) {
        guard !UserDefaults.standard.bool(forKey: v2Key) else { return }
        _ = restoreMissing(context)
        // Retire les routines d'exemple de la v1
        let old = (try? context.fetch(FetchDescriptor<WorkoutTemplate>())) ?? []
        for t in old where ["Push", "Pull", "Jambes"].contains(t.name) {
            context.delete(t)
        }
        installProtocol2(context)
        UserDefaults.standard.set(true, forKey: v2Key)
    }

    /// (exercice, séries, reps min, reps max, repos, charge, superset, note)
    typealias Item = (String, Int, Int, Int, Int, Double, Int, String)

    static func installProtocol2(_ context: ModelContext) {
        let all = (try? context.fetch(FetchDescriptor<Exercise>())) ?? []
        var byName: [String: Exercise] = [:]
        for e in all { byName[e.name] = e }

        let d = UserDefaults.standard
        d.set("Protocole 2 : Routine scolaire", forKey: Prefs.planName)
        d.set("Maintien et progression durable. Adapté à la fatigue scolaire. 2 jours poids / 1 jour poids du corps.", forKey: Prefs.planGoal)
        d.set("Repos — focus devoirs et récupération.", forKey: Prefs.dayNote(3))
        d.set("Repos — récupération nerveuse, sommeil prioritaire.", forKey: Prefs.dayNote(7))

        let routines: [(String, String, Set<Int>, Int, String, [Item])] = [
            ("Push optimisé", "Poids", [2], 0, "figure.strengthtraining.traditional", [
                ("Développé couché", 4, 5, 8, 180, 65, 0, ""),
                ("Développé militaire haltères", 3, 8, 10, 120, 15, 0, "15 kg par haltère"),
                ("Élévations latérales", 2, 15, 0, 0, 0, 1, "Superset avec l'extension triceps"),
                ("Extension triceps", 2, 12, 15, 75, 0, 1, ""),
                ("Écarté haltères", 3, 12, 0, 75, 0, 0, "Centre des pecs"),
            ]),
            ("Core", "En rentrant", [4], 3, "figure.core.training", [
                ("Relevés de jambes", 3, 15, 20, 60, 0, 0, ""),
                ("Gainage", 3, 60, 0, 60, 0, 0, "Gainage frontal"),
            ]),
            ("Basket", "Gym scolaire", [5], 5, "figure.basketball", [
                ("Basket", 1, 60, 0, 0, 0, 0, ""),
            ]),
            ("Pull optimisé", "Poids", [6], 1, "figure.rower", [
                ("Tractions pronation", 4, 6, 8, 150, 0, 0, "Ou lat pulldown (tirage vertical poulie)"),
                ("Rowing barre", 4, 8, 10, 120, 0, 0, "Barre penché ou haltère"),
                ("Shrugs barre", 3, 12, 15, 0, 0, 1, "Superset avec le face pull"),
                ("Face pull", 3, 15, 0, 75, 0, 1, "Ou oiseau"),
                ("Curl haltères alterné", 3, 8, 10, 75, 0, 0, ""),
            ]),
            ("Entretien poids du corps", "Rapide · 20 min", [1], 2, "figure.strengthtraining.functional", [
                ("Pompes", 3, 0, 0, 60, 0, 0, "3 s à la descente"),
                ("Pompes déclinées", 3, 0, 0, 60, 0, 0, ""),
                ("Gainage latéral", 3, 30, 0, 30, 0, 0, "Par côté"),
                ("Curl poignet haltères", 3, 15, 20, 45, 0, 0, "Haltères légers"),
            ]),
        ]

        for r in routines {
            let t = WorkoutTemplate(name: r.0, notes: r.1, weekdays: r.2, colorIndex: r.3, symbol: r.4)
            context.insert(t)
            for (i, it) in r.5.enumerated() {
                guard let ex = byName[it.0] else { continue }
                t.items.append(TemplateItem(order: i, exercise: ex, sets: it.1, reps: it.2, repsMax: it.3, rest: it.4, weight: it.5, superset: it.6, notes: it.7))
            }
        }
        try? context.save()
    }
}
