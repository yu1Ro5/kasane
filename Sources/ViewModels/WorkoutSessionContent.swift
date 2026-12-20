import Foundation

/// SwiftDataのrelationshipを、Workout入力画面で安定して表示するための射影。
///
/// relationshipが再faultされた際に同じモデルが一時的に複数回含まれても、永続モデルを
/// 変更せず、論理IDごとに一度だけ表示する。未確定Draftはこの射影には含めず、各種目の
/// 保存済みセットに続く行としてViewが常に一行だけ描画する。
struct WorkoutSessionContent {
    let exerciseEntries: [ExerciseEntry]

    init(exerciseEntries: [ExerciseEntry]) {
        self.exerciseEntries = Self.unique(exerciseEntries).sorted { $0.order < $1.order }
    }

    /// 新しく追加された種目が先頭に並ぶ既存のorderに従い、直近3件を表示する。
    func visibleExerciseEntries(isExpanded: Bool) -> [ExerciseEntry] {
        isExpanded ? exerciseEntries : Array(exerciseEntries.prefix(3))
    }

    /// セッションで未記録の選択可能な種目を、名称順で返す。
    func availableExercises(from exercises: [Exercise], matching searchText: String = "") -> [Exercise] {
        let recordedExerciseIDs = Set(exerciseEntries.compactMap { $0.exercise?.id })
        return
            exercises
            .filter {
                $0.isSelectable && !recordedExerciseIDs.contains($0.id)
                    && (searchText.isEmpty || $0.name.localizedStandardContains(searchText))
            }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    static func setEntries(for exerciseEntry: ExerciseEntry) -> [SetEntry] {
        unique(exerciseEntry.setEntries).sorted { $0.order < $1.order }
    }

    static func draftOrder(for exerciseEntry: ExerciseEntry) -> Int {
        (setEntries(for: exerciseEntry).map(\.order).max() ?? -1) + 1
    }

    /// 保存済みセットと画面のDraftから、表示順のコピー用データを作る。
    static func copyRecord(
        name: String,
        setEntries: [SetEntry],
        editDrafts: [UUID: SetEntryDraft] = [:],
        newSetDraft: SetEntryDraft?
    ) -> WorkoutCopyText.ExerciseRecord {
        var sets = setEntries.map { set -> WorkoutCopyText.SetRecord in
            if let draft = editDrafts[set.id] {
                return .draft(draft)
            }
            return .saved(weightKg: set.weightKg, reps: set.reps)
        }
        if let newSetDraft {
            sets.append(.draft(newSetDraft))
        }
        return WorkoutCopyText.ExerciseRecord(name: name, sets: sets)
    }

    private static func unique<Model: Identifiable>(_ models: [Model]) -> [Model]
    where Model.ID == UUID {
        var seen = Set<UUID>()
        return models.filter { seen.insert($0.id).inserted }
    }
}
