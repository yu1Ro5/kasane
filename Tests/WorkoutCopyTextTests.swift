import XCTest

@testable import KASANE

final class WorkoutCopyTextTests: XCTestCase {
    func testSingleExerciseMatchesIssueExample() {
        let exercise = WorkoutCopyText.ExerciseRecord(
            name: "ダンベルフライ",
            sets: [
                .saved(weightKg: 10, reps: 12),
                .saved(weightKg: 3, reps: 12),
                .saved(weightKg: 4, reps: 15),
            ]
        )

        XCTAssertEqual(
            WorkoutCopyText.format([exercise]),
            """
            ダンベルフライ
            10kg×12回
            3kg×12回
            4kg×15回
            """
        )
    }

    func testWorkoutPreservesExerciseAndSetOrderAndRepeats() {
        let exercises: [WorkoutCopyText.ExerciseRecord] = [
            .init(
                name: "ラットプルダウン",
                sets: [
                    .saved(weightKg: 22.6, reps: 15),
                    .saved(weightKg: 25, reps: 12),
                    .saved(weightKg: 27.3, reps: 12),
                ]),
            .init(
                name: "ベンチプレス",
                sets: [
                    .saved(weightKg: 20, reps: 10),
                    .saved(weightKg: 30, reps: 12),
                    .saved(weightKg: 30, reps: 12),
                    .saved(weightKg: 30, reps: 12),
                    .saved(weightKg: 40, reps: 8),
                ]),
            .init(
                name: "ショルダープレス",
                sets: [
                    .saved(weightKg: 15.1, reps: 12),
                    .saved(weightKg: 15.1, reps: 12),
                    .saved(weightKg: 15.1, reps: 12),
                ]),
        ]

        XCTAssertEqual(
            WorkoutCopyText.format(exercises),
            """
            ラットプルダウン
            22.6kg×15回
            25kg×12回
            27.3kg×12回

            ベンチプレス
            20kg×10回
            30kg×12回
            30kg×12回
            30kg×12回
            40kg×8回

            ショルダープレス
            15.1kg×12回
            15.1kg×12回
            15.1kg×12回
            """
        )
    }

    func testDraftsUseExistingInputRulesAndAlwaysOutputPeriod() {
        let exercise = WorkoutCopyText.ExerciseRecord(
            name: "ベンチプレス",
            sets: [
                .draft(SetEntryDraft(weight: "30,00", reps: "12")),
                .draft(SetEntryDraft(weight: "22,60", reps: "15")),
                .draft(SetEntryDraft(weight: "22,65", reps: "10")),
            ])

        XCTAssertEqual(
            WorkoutCopyText.format([exercise], decimalSeparator: ","),
            "ベンチプレス\n30kg×12回\n22.6kg×15回\n22.65kg×10回"
        )
    }

    func testNumbersUseNoGroupingOrFloatingPointArtifacts() {
        let exercise = WorkoutCopyText.ExerciseRecord(
            name: "レッグプレス",
            sets: [
                .saved(weightKg: 0.1 + 0.2, reps: 10),
                .saved(weightKg: 1234.25, reps: 1234),
            ])

        XCTAssertEqual(WorkoutCopyText.format([exercise]), "レッグプレス\n0.3kg×10回\n1234.25kg×1234回")
    }

    func testBodyweightUsesZeroKilograms() {
        let exercise = WorkoutCopyText.ExerciseRecord(
            name: "懸垂",
            sets: [
                .saved(weightKg: 0, reps: 8),
                .draft(SetEntryDraft(weight: "0", reps: "5")),
            ])

        XCTAssertEqual(WorkoutCopyText.format([exercise]), "懸垂\n0kg×8回\n0kg×5回")
    }

    func testEmptyAndInvalidSetInputsAreExcluded() {
        let exercise = WorkoutCopyText.ExerciseRecord(
            name: "ベンチプレス",
            sets: [
                .draft(SetEntryDraft()),
                .draft(SetEntryDraft(weight: "30")),
                .saved(weightKg: 40, reps: 8),
                .draft(SetEntryDraft(reps: "12")),
                .draft(SetEntryDraft(weight: "0", reps: "0")),
                .draft(SetEntryDraft(weight: "30.125", reps: "12")),
                .draft(SetEntryDraft(weight: "45", reps: "6")),
            ])

        XCTAssertEqual(
            WorkoutCopyText.format([exercise], decimalSeparator: "."),
            "ベンチプレス\n40kg×8回\n45kg×6回"
        )
    }

    func testExercisesWithoutValidSetsDoNotCreateBlankLines() {
        let exercises: [WorkoutCopyText.ExerciseRecord] = [
            .init(name: "記録なし", sets: []),
            .init(name: "ラットプルダウン", sets: [.saved(weightKg: 25, reps: 12)]),
            .init(name: "入力途中", sets: [.draft(SetEntryDraft(weight: "15"))]),
            .init(name: "ショルダープレス", sets: [.saved(weightKg: 15.1, reps: 12)]),
            .init(name: "記録なし", sets: []),
        ]

        XCTAssertEqual(
            WorkoutCopyText.format(exercises),
            "ラットプルダウン\n25kg×12回\n\nショルダープレス\n15.1kg×12回"
        )
    }

    func testEmptyWorkoutAndWorkoutWithOnlyInvalidSetsReturnEmptyText() {
        XCTAssertEqual(WorkoutCopyText.format([]), "")
        XCTAssertEqual(
            WorkoutCopyText.format([
                .init(name: "記録なし", sets: []),
                .init(name: "入力途中", sets: [.draft(SetEntryDraft(weight: "45"))]),
            ]),
            ""
        )
    }

    func testExerciseNameStaysOnOneLineWithoutOuterWhitespace() {
        let exercise = WorkoutCopyText.ExerciseRecord(
            name: " ラット\n \n プルダウン ",
            sets: [.saved(weightKg: 25, reps: 12)]
        )

        XCTAssertEqual(WorkoutCopyText.format([exercise]), "ラット プルダウン\n25kg×12回")
    }
}
