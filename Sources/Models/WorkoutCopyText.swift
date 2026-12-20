import Foundation

enum WorkoutCopyText {
    struct ExerciseRecord {
        let name: String
        let sets: [SetRecord]
    }

    enum SetRecord {
        case saved(weightKg: Double, reps: Int)
        case draft(SetEntryDraft)

        fileprivate func values(decimalSeparator: String) -> (weight: Double, reps: Int)? {
            switch self {
            case .saved(let weightKg, let reps):
                guard weightKg.isFinite, weightKg >= 0, reps > 0 else { return nil }
                return (weightKg, reps)
            case .draft(let draft):
                return draft.values(decimalSeparator: decimalSeparator)
            }
        }
    }

    static func format(
        _ exercises: [ExerciseRecord],
        decimalSeparator: String = Locale.current.decimalSeparator ?? "."
    ) -> String {
        exercises.compactMap { exercise in
            let lines = exercise.sets.compactMap { set -> String? in
                guard let values = set.values(decimalSeparator: decimalSeparator) else { return nil }
                let weight = WorkoutSetDisplayFormatter.editableWeightValue(values.weight == 0 ? 0 : values.weight)
                return "\(weight)kg×\(values.reps)回"
            }
            guard !lines.isEmpty else { return nil }
            let name = exercise.name.split(whereSeparator: \.isNewline)
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }
                .joined(separator: " ")
            return ([name] + lines).joined(separator: "\n")
        }.joined(separator: "\n\n")
    }
}
