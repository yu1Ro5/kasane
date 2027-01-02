import SwiftData
import SwiftUI

@main
struct KASANEApp: App {
    @UIApplicationDelegateAdaptor(WorkoutEndReminderAppDelegate.self) private var appDelegate
    private let container: Result<ModelContainer, Error>
    @State private var workoutEndReminderCoordinator: WorkoutEndReminderCoordinator

    init() {
        container = Result {
            let container = try AppModelContainer.make()
            try ExerciseCatalogService(context: ModelContext(container)).seed()
            return container
        }
        _workoutEndReminderCoordinator = State(
            initialValue: WorkoutEndReminderCoordinator.live()
        )
    }

    var body: some Scene {
        WindowGroup {
            switch container {
            case .success(let container):
                AppRootTabView(
                    referenceDate: AppModelContainer.referenceDate(),
                    monthlyInsightGenerator: AppModelContainer.monthlyInsightGenerator()
                )
                .modelContainer(container)
                .environment(workoutEndReminderCoordinator)
            case .failure(let error):
                ContentUnavailableView(
                    "データを読み込めませんでした",
                    systemImage: "exclamationmark.triangle",
                    description: Text(error.localizedDescription)
                )
            }
        }
    }
}

@MainActor
private enum AppModelContainer {
    private static let schema = Schema(versionedSchema: CurrentKASANESchema.self)

    static func make(arguments: [String] = ProcessInfo.processInfo.arguments) throws -> ModelContainer {
        guard arguments.contains("--ui-testing") else {
            return try KASANEPersistenceCoordinator().make()
        }

        let container = try ModelContainer(
            for: schema,
            configurations: ModelConfiguration(
                schema: schema,
                isStoredInMemoryOnly: true,
                cloudKitDatabase: .none
            )
        )
        if fixtureName(in: arguments) == "workout-set-layout" {
            try insertWorkoutSetLayoutFixture(into: container.mainContext)
        } else if fixtureName(in: arguments) == "workout-candidate-entry" {
            try insertWorkoutCandidateEntryFixture(into: container.mainContext)
        } else if fixtureName(in: arguments) == "workout-insight-no-improvement" {
            try insertWorkoutInsightNoImprovementFixture(into: container.mainContext)
        } else if fixtureName(in: arguments) == "personal-record" {
            try insertPersonalRecordFixture(into: container.mainContext)
        } else if fixtureName(in: arguments) == "workout-history" {
            try insertHistoryFixture(into: container.mainContext)
        } else if fixtureName(in: arguments) == "smart-start" {
            try insertOverviewRecentWorkoutsFixture(into: container.mainContext)
            let activeSessions = try container.mainContext.fetch(
                FetchDescriptor<WorkoutSession>(predicate: #Predicate { $0.endedAt == nil })
            )
            for session in activeSessions { container.mainContext.delete(session) }
            try container.mainContext.save()
        } else if fixtureName(in: arguments) == "overview-calendar" {
            try insertOverviewRecentWorkoutsFixture(into: container.mainContext)
            guard let id = UUID(uuidString: "40000000-0000-4000-8000-000000000007") else {
                throw FixtureError.invalidIdentifier
            }
            let session = WorkoutSession(
                id: id,
                startedAt: Date(timeIntervalSince1970: 1_788_577_200),
                endedAt: Date(timeIntervalSince1970: 1_788_579_000)
            )
            container.mainContext.insert(session)
            try container.mainContext.save()
        } else if fixtureName(in: arguments) == "overview-recent-workouts" {
            try insertOverviewRecentWorkoutsFixture(into: container.mainContext)
        } else if fixtureName(in: arguments) == "overview-previous-month" {
            try insertOverviewPreviousMonthFixture(into: container.mainContext)
        }
        return container
    }

    private static func insertWorkoutInsightNoImprovementFixture(
        into context: ModelContext
    ) throws {
        let exercise = Exercise(name: "チェストプレス", primaryBodyPart: .chest)
        context.insert(exercise)

        let previous = WorkoutSession(
            startedAt: Date(timeIntervalSince1970: 1_766_793_600),
            endedAt: Date(timeIntervalSince1970: 1_766_797_200)
        )
        context.insert(previous)
        let previousEntry = ExerciseEntry(
            workoutSession: previous,
            exercise: exercise,
            order: 0
        )
        context.insert(previousEntry)
        context.insert(
            SetEntry(exerciseEntry: previousEntry, order: 0, weightKg: 40, reps: 10)
        )

        let current = WorkoutSession(
            startedAt: Date(timeIntervalSince1970: 1_767_225_600)
        )
        context.insert(current)
        let currentEntry = ExerciseEntry(
            workoutSession: current,
            exercise: exercise,
            order: 0
        )
        context.insert(currentEntry)
        context.insert(
            SetEntry(exerciseEntry: currentEntry, order: 0, weightKg: 40, reps: 10)
        )
        try context.save()
    }

    private static func fixtureName(in arguments: [String]) -> String? {
        guard let optionIndex = arguments.firstIndex(of: "--fixture") else { return nil }
        let valueIndex = arguments.index(after: optionIndex)
        guard valueIndex < arguments.endIndex else { return nil }
        return arguments[valueIndex]
    }

    static func referenceDate(arguments: [String] = ProcessInfo.processInfo.arguments) -> Date? {
        guard arguments.contains("--ui-testing") else { return nil }
        return Date(timeIntervalSince1970: 1_788_656_400)
    }

    static func monthlyInsightGenerator(
        arguments: [String] = ProcessInfo.processInfo.arguments
    ) -> any MonthlyInsightGenerating {
        if arguments.contains("--monthly-insight-unavailable") {
            return UnavailableMonthlyInsightGenerator()
        }
        if arguments.contains("--ui-testing") {
            return FixtureMonthlyInsightGenerator()
        }
        return AppleIntelligenceMonthlyInsightGenerator()
    }

    private static func insertWorkoutSetLayoutFixture(into context: ModelContext) throws {
        guard let sessionID = UUID(uuidString: "10000000-0000-4000-8000-000000000001") else {
            throw FixtureError.invalidIdentifier
        }
        let session = WorkoutSession(
            id: sessionID,
            startedAt: Date(timeIntervalSince1970: 1_767_225_600)
        )
        context.insert(session)
        guard
            let seatedRowExerciseID = UUID(
                uuidString: "00000000-0000-4000-8000-000000000006"
            ),
            let seatedRowEntryID = UUID(
                uuidString: "21000000-0000-4000-8000-000000000001"
            ),
            let latPulldownExerciseID = UUID(
                uuidString: "20000000-0000-4000-8000-000000000002"
            ),
            let latPulldownEntryID = UUID(
                uuidString: "21000000-0000-4000-8000-000000000002"
            ),
            let shoulderPressExerciseID = UUID(
                uuidString: "00000000-0000-4000-8000-000000000009"
            )
        else {
            throw FixtureError.invalidIdentifier
        }
        let fixtures: [(UUID, UUID, String, [(Double, Int)])] = [
            (
                seatedRowExerciseID, seatedRowEntryID, "ラットプルダウン",
                [(40, 10), (40, 10), (42.5, 8)]
            ),
            (
                latPulldownExerciseID, latPulldownEntryID, "前回記録なし",
                [(35, 10), (37.5, 10)]
            ),
        ]
        var previousExercise: Exercise?
        for (entryOrder, fixture) in fixtures.enumerated() {
            let exercise = Exercise(
                id: fixture.0,
                name: fixture.2,
                primaryBodyPart: .back
            )
            context.insert(exercise)
            if fixture.0 == seatedRowExerciseID { previousExercise = exercise }
            let entry = ExerciseEntry(
                id: fixture.1,
                workoutSession: session,
                exercise: exercise,
                order: entryOrder
            )
            context.insert(entry)
            for (setOrder, values) in fixture.3.enumerated() {
                context.insert(
                    SetEntry(
                        exerciseEntry: entry,
                        order: setOrder,
                        weightKg: values.0,
                        reps: values.1
                    )
                )
            }
        }

        guard let previousExercise else { throw FixtureError.invalidIdentifier }
        let previousSession = WorkoutSession(
            startedAt: Date(timeIntervalSince1970: 1_766_793_600),
            endedAt: Date(timeIntervalSince1970: 1_766_797_200)
        )
        context.insert(previousSession)
        let previousEntry = ExerciseEntry(
            workoutSession: previousSession,
            exercise: previousExercise,
            order: 0
        )
        context.insert(previousEntry)
        for (order, values) in [(40.0, 10), (40.0, 10), (40.0, 8)].enumerated() {
            context.insert(
                SetEntry(
                    exerciseEntry: previousEntry,
                    order: order,
                    weightKg: values.0,
                    reps: values.1
                )
            )
        }

        let shoulderPress = Exercise(
            id: shoulderPressExerciseID,
            name: "ショルダープレス",
            primaryBodyPart: .shoulders
        )
        context.insert(shoulderPress)
        let previousShoulderPressEntry = ExerciseEntry(
            workoutSession: previousSession,
            exercise: shoulderPress,
            order: 1
        )
        context.insert(previousShoulderPressEntry)
        for order in 0..<3 {
            context.insert(
                SetEntry(
                    exerciseEntry: previousShoulderPressEntry,
                    order: order,
                    weightKg: 14,
                    reps: 12
                )
            )
        }
        try context.save()
    }

    private static func insertWorkoutCandidateEntryFixture(into context: ModelContext) throws {
        guard let exerciseID = UUID(uuidString: "00000000-0000-4000-8000-000000000009") else {
            throw FixtureError.invalidIdentifier
        }
        let exercise = Exercise(id: exerciseID, name: "ショルダープレス", primaryBodyPart: .shoulders)
        let previous = WorkoutSession(
            startedAt: Date(timeIntervalSince1970: 1_766_793_600),
            endedAt: Date(timeIntervalSince1970: 1_766_797_200)
        )
        let current = WorkoutSession(startedAt: Date(timeIntervalSince1970: 1_767_225_600))
        let entry = ExerciseEntry(workoutSession: previous, exercise: exercise, order: 0)
        context.insert(exercise)
        context.insert(previous)
        context.insert(current)
        context.insert(entry)
        context.insert(SetEntry(exerciseEntry: entry, order: 0, weightKg: 54, reps: 15))
        context.insert(SetEntry(exerciseEntry: entry, order: 1, weightKg: 50, reps: 10))
        try context.save()
    }

    private static func insertPersonalRecordFixture(into context: ModelContext) throws {
        guard let exerciseID = UUID(uuidString: "60000000-0000-4000-8000-000000000001") else {
            throw FixtureError.invalidIdentifier
        }
        let exercise = Exercise(id: exerciseID, name: "レッグプレス", primaryBodyPart: .legs)
        context.insert(exercise)

        let previous = WorkoutSession(
            startedAt: Date(timeIntervalSince1970: 1_766_793_600),
            endedAt: Date(timeIntervalSince1970: 1_766_797_200)
        )
        context.insert(previous)
        let previousEntry = ExerciseEntry(workoutSession: previous, exercise: exercise, order: 0)
        context.insert(previousEntry)
        context.insert(
            SetEntry(exerciseEntry: previousEntry, order: 0, weightKg: 63, reps: 10)
        )

        let current = WorkoutSession(startedAt: Date(timeIntervalSince1970: 1_767_225_600))
        context.insert(current)
        let currentEntry = ExerciseEntry(workoutSession: current, exercise: exercise, order: 0)
        context.insert(currentEntry)
        context.insert(SetEntry(exerciseEntry: currentEntry, order: 0, weightKg: 72, reps: 8))
        try context.save()
    }

    private static func insertHistoryFixture(into context: ModelContext) throws {
        guard let sessionID = UUID(uuidString: "50000000-0000-4000-8000-000000000001") else {
            throw FixtureError.invalidIdentifier
        }
        let session = WorkoutSession(
            id: sessionID,
            startedAt: Date(timeIntervalSince1970: 1_767_229_200),
            endedAt: Date(timeIntervalSince1970: 1_767_232_320)
        )
        let fixtures: [(String, BodyPart)] = [
            ("ベンチプレス", .chest),
            ("ラットプルダウン", .back),
            ("スクワット", .legs),
        ]

        context.insert(session)
        for (order, fixture) in fixtures.enumerated() {
            let exercise = Exercise(name: fixture.0, primaryBodyPart: fixture.1)
            context.insert(exercise)
            let entry = ExerciseEntry(workoutSession: session, exercise: exercise, order: order)
            context.insert(entry)
            let setFixtures: [(Double, Int)] =
                order == 0
                ? [(40, 10), (42.5, 8), (4.5, 12), (100, 6), (22.25, 8)]
                : order == 1 ? [(0, 12), (22.5, 8)] : [(60, 10)]
            for (setOrder, setFixture) in setFixtures.enumerated() {
                context.insert(
                    SetEntry(
                        exerciseEntry: entry,
                        order: setOrder,
                        weightKg: setFixture.0,
                        reps: setFixture.1
                    )
                )
            }
        }
        guard
            let historyEditExerciseID = UUID(
                uuidString: "30000000-0000-4000-8000-000000000001"
            )
        else {
            throw FixtureError.invalidIdentifier
        }
        context.insert(
            Exercise(
                id: historyEditExerciseID,
                name: "履歴編集テスト種目",
                primaryBodyPart: .fullBody
            )
        )
        // 一覧の密度、長い種目名、大きな集計値を同じScreenshot scenarioで確認する。
        for index in 1...4 {
            let endedAt = session.endedAt?.addingTimeInterval(Double(-index * 86_400))
            let older = WorkoutSession(
                startedAt: session.startedAt.addingTimeInterval(Double(-index * 86_400)),
                endedAt: endedAt
            )
            context.insert(older)
            let exercise = Exercise(
                name: index == 1
                    ? "トライセプスプレスダウン（ロープアタッチメント）、レッグエクステンション"
                    : "ダンベルカール",
                primaryBodyPart: .other
            )
            context.insert(exercise)
            let entry = ExerciseEntry(workoutSession: older, exercise: exercise, order: 0)
            context.insert(entry)
            context.insert(SetEntry(exerciseEntry: entry, order: 0, weightKg: 100, reps: 100))
        }
        try context.save()
    }

    private static func insertOverviewRecentWorkoutsFixture(into context: ModelContext) throws {
        let fixtures: [(String, TimeInterval, TimeInterval?, [(String, BodyPart)])] = [
            (
                "40000000-0000-4000-8000-000000000001",
                1_788_570_000,
                1_788_573_600,
                [("ベンチプレス", .chest), ("ラットプルダウン", .back)]
            ),
            (
                "40000000-0000-4000-8000-000000000002",
                1_788_397_200,
                1_788_399_900,
                [("スクワット", .legs)]
            ),
            (
                "40000000-0000-4000-8000-000000000003",
                1_788_224_400,
                1_788_226_800,
                [("ショルダープレス", .shoulders)]
            ),
            (
                "40000000-0000-4000-8000-000000000004",
                1_787_878_800,
                1_787_880_600,
                [("デッドリフト", .back), ("ベンチプレス", .chest), ("ショルダープレス", .shoulders)]
            ),
            (
                "40000000-0000-4000-8000-000000000006",
                1_787_705_800,
                1_787_707_000,
                [("プランク", .core)]
            ),
            (
                "40000000-0000-4000-8000-000000000005",
                1_788_656_400,
                nil,
                [("アクティブテスト種目", .fullBody)]
            ),
        ]

        var exercisesByName: [String: Exercise] = [:]
        for (sessionIndex, fixture) in fixtures.enumerated() {
            guard let sessionID = UUID(uuidString: fixture.0) else {
                throw FixtureError.invalidIdentifier
            }
            let session = WorkoutSession(
                id: sessionID,
                startedAt: Date(timeIntervalSince1970: fixture.1),
                endedAt: fixture.2.map(Date.init(timeIntervalSince1970:))
            )
            context.insert(session)
            for (order, exerciseFixture) in fixture.3.enumerated() {
                let exercise: Exercise
                if let existing = exercisesByName[exerciseFixture.0] {
                    exercise = existing
                } else {
                    exercise = Exercise(
                        name: exerciseFixture.0,
                        primaryBodyPart: exerciseFixture.1
                    )
                    exercisesByName[exerciseFixture.0] = exercise
                    context.insert(exercise)
                }
                let entry = ExerciseEntry(workoutSession: session, exercise: exercise, order: order)
                session.exerciseEntries.append(entry)
                context.insert(entry)
                let set = SetEntry(
                    exerciseEntry: entry,
                    order: 0,
                    weightKg: exerciseFixture.0 == "プランク" ? 0 : Double(65 - sessionIndex * 5 + order * 5),
                    reps: 10
                )
                entry.setEntries.append(set)
                context.insert(set)
            }
        }
        try context.save()
    }

    private static func insertOverviewPreviousMonthFixture(into context: ModelContext) throws {
        let exercise = Exercise(name: "デッドリフト", primaryBodyPart: .back)
        context.insert(exercise)
        for (index, start) in [1_787_878_800.0, 1_787_274_000.0].enumerated() {
            let session = WorkoutSession(
                startedAt: Date(timeIntervalSince1970: start),
                endedAt: Date(timeIntervalSince1970: start + 1_800)
            )
            context.insert(session)
            let entry = ExerciseEntry(workoutSession: session, exercise: exercise, order: 0)
            context.insert(entry)
            context.insert(
                SetEntry(
                    exerciseEntry: entry,
                    order: 0,
                    weightKg: Double(80 + index * 5),
                    reps: 5
                )
            )
        }
        try context.save()
    }

    private enum FixtureError: Error {
        case invalidIdentifier
    }
}

@MainActor
private struct UnavailableMonthlyInsightGenerator: MonthlyInsightGenerating {
    func generate(from facts: MonthlyInsightFacts) async throws -> GeneratedMonthlyInsight {
        throw MonthlyInsightGenerationError.unavailable
    }
}
