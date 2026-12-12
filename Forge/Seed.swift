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
        ("Ab wheel", .abs, .other, "Gainage serré, roule loin sans cambrer."),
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
    ]

    static func seedIfNeeded(_ context: ModelContext) {
        let count = (try? context.fetchCount(FetchDescriptor<Exercise>())) ?? 0
        guard count == 0 else { return }
        var byName: [String: Exercise] = [:]
        for d in exercises {
            let e = Exercise(name: d.0, muscle: d.1, equipment: d.2, instructions: d.3)
            context.insert(e)
            byName[d.0] = e
        }
        seedTemplates(context, byName: byName)
        try? context.save()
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

    private static func seedTemplates(_ context: ModelContext, byName: [String: Exercise]) {
        let defs: [(String, Set<Int>, [(String, Int, Int, Int)])] = [
            ("Push", [2, 5], [
                ("Développé couché", 4, 8, 150),
                ("Développé incliné haltères", 3, 10, 120),
                ("Développé haltères assis", 3, 10, 120),
                ("Élévations latérales", 4, 15, 60),
                ("Extension poulie corde", 3, 12, 60),
                ("Extension nuque haltère", 3, 12, 60),
            ]),
            ("Pull", [3, 6], [
                ("Tractions pronation", 4, 8, 150),
                ("Rowing barre", 4, 8, 120),
                ("Tirage horizontal poulie", 3, 12, 90),
                ("Face pull", 3, 15, 60),
                ("Curl barre EZ", 3, 10, 60),
                ("Curl marteau", 3, 12, 60),
            ]),
            ("Jambes", [7], [
                ("Squat barre", 4, 6, 180),
                ("Soulevé de terre roumain", 3, 10, 150),
                ("Presse à cuisses", 3, 12, 120),
                ("Leg curl assis", 3, 12, 90),
                ("Mollets debout", 4, 15, 60),
                ("Relevé de jambes suspendu", 3, 12, 60),
            ]),
        ]
        for (name, days, items) in defs {
            let t = WorkoutTemplate(name: name, weekdays: days)
            context.insert(t)
            for (i, it) in items.enumerated() {
                guard let ex = byName[it.0] else { continue }
                t.items.append(TemplateItem(order: i, exercise: ex, sets: it.1, reps: it.2, rest: it.3))
            }
        }
    }
}
