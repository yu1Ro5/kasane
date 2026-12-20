import SwiftData
import SwiftUI

struct WorkoutSessionView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var accessibilityReduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(WorkoutEndReminderCoordinator.self) private var reminderCoordinator
    @Bindable var session: WorkoutSession
    @Bindable var draftStore: WorkoutDraftStore
    let onReturnHome: () -> Void

    @Query(sort: \Exercise.name) private var exercises: [Exercise]
    @Query(sort: \ExerciseEntry.order) private var observedExerciseEntries: [ExerciseEntry]
    @Query(sort: \SetEntry.order) private var observedSetEntries: [SetEntry]
    @Query(sort: \WorkoutSession.startedAt, order: .reverse) private var observedSessions: [WorkoutSession]

    @State private var selectedExerciseID: UUID?
    @State private var isShowingQuickInput = false
    @State private var searchText = ""
    @State private var isSearching = false
    @FocusState private var isSearchFocused: Bool
    @State private var expandedWorkoutID: UUID?
    @State private var expandedBodyParts: Set<BodyPart> = []
    @State private var isConfirmingDiscard = false
    @State private var isConfirmingFinish = false
    @State private var isConfirmingEmptyDiscard = false
    @State private var isFinishing = false
    @State private var completionSummary: WorkoutCompletionSummary?
    @State private var completionInsightFacts: WorkoutInsightFacts?
    @State private var personalRecords: [PersonalRecordAchievement] = []
    @State private var errorTitle = ""
    @State private var errorMessage: String?

    private static let bodyPartDisplayOrder: [BodyPart] = [
        .chest,
        .back,
        .shoulders,
        .arms,
        .legs,
        .core,
        .fullBody,
        .other,
    ]

    private var content: WorkoutSessionContent {
        WorkoutSessionContent(
            exerciseEntries: observedExerciseEntries.filter { $0.workoutSession?.id == session.id }
        )
    }

    private var sortedEntries: [ExerciseEntry] {
        content.exerciseEntries
    }

    private var availableExercises: [Exercise] {
        content.availableExercises(from: exercises, matching: searchText)
    }

    var body: some View {
        List {
            if searchText.isEmpty {
                Section {
                    if sortedEntries.isEmpty {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("まだ記録した種目はありません")
                            Text("下の種目一覧から、トレーニングする種目を選んでください。")
                                .font(.subheadline)
                                .accessibilityIdentifier("workout-empty-exercise-hint")
                            Text(
                                "開始: \(session.startedAt.formatted(date: .abbreviated, time: .shortened))"
                            )
                            .font(.subheadline)
                        }
                        .foregroundStyle(.secondary)
                    } else {
                        ForEach(content.visibleExerciseEntries(isExpanded: expandedWorkoutID == session.id)) { entry in
                            if let exercise = entry.exercise {
                                Button {
                                    selectedExerciseID = exercise.id
                                } label: {
                                    WorkoutExerciseListRow(
                                        name: entry.exerciseNameSnapshot,
                                        detail: currentSummary(for: entry)
                                    )
                                }
                                .buttonStyle(.plain)
                                .accessibilityIdentifier(
                                    "current-exercise-\(exercise.id.uuidString)"
                                )
                            } else {
                                WorkoutExerciseListRow(
                                    name: entry.exerciseNameSnapshot,
                                    detail: currentSummary(for: entry),
                                    showsDisclosureIndicator: false
                                )
                            }
                        }
                    }
                    if sortedEntries.count > 3 {
                        Button(expandedWorkoutID == session.id ? "折りたたむ" : "すべて表示（\(sortedEntries.count)種目）") {
                            expandedWorkoutID = expandedWorkoutID == session.id ? nil : session.id
                        }
                        .accessibilityIdentifier("workout-current-exercises-toggle")
                        .accessibilityValue(expandedWorkoutID == session.id ? "展開中" : "折りたたみ中")
                    }
                } header: {
                    HStack {
                        Text("今回のワークアウト")
                            .accessibilityAddTraits(.isHeader)
                        Spacer()
                        WorkoutCopyButton(text: copyText, label: "ワークアウト全体の記録をコピー")
                            .accessibilityIdentifier("workout-copy-session")
                    }
                }
            }

            Section {
                if isSearching {
                    let searchLayout =
                        dynamicTypeSize.isAccessibilitySize
                        ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout())
                    searchLayout {
                        TextField("種目名を検索", text: $searchText)
                            .textFieldStyle(.roundedBorder)
                            .focused($isSearchFocused)
                            .task { isSearchFocused = true }
                            .frame(minHeight: 44)
                            .submitLabel(.search)
                            .autocorrectionDisabled()
                            .accessibilityIdentifier("workout-exercise-search-field")
                        if !searchText.isEmpty {
                            Button("クリア", systemImage: "xmark.circle.fill") {
                                searchText = ""
                            }
                            .labelStyle(.iconOnly)
                            .foregroundStyle(.secondary)
                            .frame(minWidth: 44, minHeight: 44)
                            .accessibilityIdentifier("workout-exercise-search-clear")
                        }
                        Button("キャンセル") {
                            searchText = ""
                            isSearching = false
                            isSearchFocused = false
                        }
                        .frame(minHeight: 44)
                        .accessibilityIdentifier("workout-exercise-search-cancel")
                    }
                    .buttonStyle(.borderless)
                    .listRowSeparator(.hidden)
                }
                if availableExercises.isEmpty {
                    if searchText.isEmpty {
                        Text("記録できる種目はありません")
                            .foregroundStyle(.secondary)
                    } else {
                        ContentUnavailableView.search(text: searchText)
                    }
                } else if searchText.isEmpty {
                    ForEach(Self.bodyPartDisplayOrder, id: \.self) { bodyPart in
                        let bodyPartExercises = availableExercises(for: bodyPart)
                        if !bodyPartExercises.isEmpty {
                            bodyPartHeader(bodyPart, exerciseCount: bodyPartExercises.count)

                            if expandedBodyParts.contains(bodyPart) {
                                ForEach(bodyPartExercises) { exercise in
                                    availableExerciseButton(exercise)
                                }
                            }
                        }
                    }
                } else {
                    ForEach(availableExercises) { exercise in
                        availableExerciseButton(exercise)
                    }
                }
            } header: {
                HStack {
                    Text("すべての種目")
                    Spacer()
                    Button("種目を検索", systemImage: "magnifyingglass") {
                        isSearching = true
                        isSearchFocused = true
                    }
                    .labelStyle(.iconOnly)
                    .frame(minWidth: 44, minHeight: 44)
                    .accessibilityIdentifier("workout-exercise-search-button")
                }
            }

            if searchText.isEmpty {
                Section {
                    Button("AIでまとめて入力", systemImage: "sparkles") {
                        isShowingQuickInput = true
                    }
                    .disabled(quickInputAvailability != .available)
                    .accessibilityIdentifier("workout-ai-quick-input-button")
                    .accessibilityHint(quickInputAvailability.unavailableMessage ?? "文章から複数セットを追加")
                } footer: {
                    if let message = quickInputAvailability.unavailableMessage {
                        Text(message)
                    }
                }
            }
        }
        .navigationTitle("ワークアウト")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: session.id) {
            expandedWorkoutID = nil
            searchText = ""
            isSearching = false
            isSearchFocused = false
        }
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("終了", systemImage: "checkmark") { requestFinish() }
                    .buttonStyle(.borderedProminent)
                    .disabled(isFinishing)
            }
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button("ワークアウトを中止", systemImage: "trash", role: .destructive) {
                        isConfirmingDiscard = true
                    }
                } label: {
                    Label("その他", systemImage: "ellipsis.circle")
                }
            }
        }
        .navigationDestination(item: $selectedExerciseID) { exerciseID in
            if let exercise = exercises.first(where: { $0.id == exerciseID }) {
                WorkoutExerciseInputView(
                    session: session,
                    exercise: exercise,
                    draftStore: draftStore
                )
            } else {
                ContentUnavailableView("種目を開けません", systemImage: "exclamationmark.triangle")
            }
        }
        .navigationDestination(isPresented: $isShowingQuickInput) {
            WorkoutQuickInputView(
                session: session,
                draftStore: draftStore,
                exercises: exercises,
                parser: quickInputParser
            )
        }
        .onChange(of: selectedExerciseID) { oldValue, newValue in
            guard newValue == nil, let exerciseID = oldValue else { return }
            commitCurrentSetIfNeeded(for: exerciseID)
        }
        .navigationDestination(item: $completionSummary) { summary in
            PersonalRecordSequenceView(
                achievements: personalRecords,
                summary: summary,
                insightFacts: completionInsightFacts,
                insightGenerator: workoutInsightGenerator,
                onReturnHome: returnHomeAfterCompletion
            )
        }
        .confirmationDialog("ワークアウトを中止しますか？", isPresented: $isConfirmingDiscard) {
            Button("中止する", role: .destructive) { discardWorkout() }
            Button("続ける", role: .cancel) {}
        } message: {
            Text("このワークアウトの記録は削除され、元に戻せません。")
        }
        .confirmationDialog("ワークアウトを終了しますか？", isPresented: $isConfirmingFinish) {
            Button("終了して保存") { finishWorkout() }
            Button("キャンセル", role: .cancel) {}
        } message: {
            Text("記録済み: \(completionCounts.exerciseCount)種目・\(completionCounts.setCount)セット")
        }
        .confirmationDialog("記録されたセットがありません", isPresented: $isConfirmingEmptyDiscard) {
            Button("中止する", role: .destructive) { discardWorkout() }
            Button("続ける", role: .cancel) {}
        } message: {
            Text("完了済みとして保存せず、このワークアウトを中止します。")
        }
        .alert(errorTitle, isPresented: errorIsPresented) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "不明なエラーが発生しました。")
        }
    }

    private func availableExercises(for bodyPart: BodyPart) -> [Exercise] {
        availableExercises.filter { $0.bodyPart == bodyPart }
    }

    private func bodyPartHeader(_ bodyPart: BodyPart, exerciseCount: Int) -> some View {
        let isExpanded = expandedBodyParts.contains(bodyPart)
        return Button {
            withAnimation(accessibilityReduceMotion ? nil : .easeInOut(duration: 0.2)) {
                toggle(bodyPart)
            }
        } label: {
            HStack {
                Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                    .foregroundStyle(.secondary)
                Text(bodyPart.displayName)
                    .foregroundStyle(.primary)
                Spacer(minLength: 8)
                Text(exerciseCount, format: .number)
                    .foregroundStyle(.secondary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("workout-body-part-\(bodyPart.rawValue)")
        .accessibilityLabel("\(bodyPart.displayName)、\(exerciseCount)種目")
        .accessibilityValue(isExpanded ? "展開中" : "折りたたみ中")
        .accessibilityHint(isExpanded ? "ダブルタップで折りたたみます" : "ダブルタップで展開します")
    }

    private func toggle(_ bodyPart: BodyPart) {
        if expandedBodyParts.contains(bodyPart) {
            expandedBodyParts.remove(bodyPart)
        } else {
            expandedBodyParts.insert(bodyPart)
        }
    }

    private func availableExerciseButton(_ exercise: Exercise) -> some View {
        Button {
            selectedExerciseID = exercise.id
        } label: {
            WorkoutExerciseListRow(
                name: exercise.name,
                detail: previousSummary(for: exercise)
            )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("available-exercise-\(exercise.id.uuidString)")
    }

    private var errorIsPresented: Binding<Bool> {
        Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })
    }

    private var usesQuickInputFixture: Bool {
        ProcessInfo.processInfo.arguments.contains("--workout-ai-fixture")
    }

    private var quickInputAvailability: WorkoutQuickInputAvailability {
        usesQuickInputFixture ? .available : AppleIntelligenceWorkoutQuickInputParser.availability()
    }

    private var quickInputParser: any WorkoutQuickInputParsing {
        if ProcessInfo.processInfo.arguments.contains("--workout-ai-error-fixture") {
            return FailingFixtureWorkoutQuickInputParser()
        }
        return usesQuickInputFixture
            ? FixtureWorkoutQuickInputParser() : AppleIntelligenceWorkoutQuickInputParser()
    }

    private var workoutInsightGenerator: any WorkoutInsightGenerating {
        ProcessInfo.processInfo.arguments.contains("--workout-insight-fixture")
            ? FixtureWorkoutInsightGenerator() : AppleIntelligenceWorkoutInsightGenerator()
    }

    private var sessionDrafts: [UUID: SetEntryDraft] {
        draftStore.drafts(for: session.id)
    }

    private var copyText: String {
        let drafts = sessionDrafts
        return WorkoutCopyText.format(
            sortedEntries.map { entry in
                WorkoutSessionContent.copyRecord(
                    name: entry.exerciseNameSnapshot,
                    setEntries: sortedSets(for: entry),
                    newSetDraft: drafts[entry.id]
                )
            }
        )
    }

    private var pendingExerciseDrafts: [UUID: SetEntryDraft] {
        draftStore.pendingDrafts(for: session.id)
    }

    private var completionCounts: (exerciseCount: Int, setCount: Int) {
        let entries = sortedEntries.filter {
            !sortedSets(for: $0).isEmpty || sessionDrafts[$0.id]?.values() != nil
        }
        return (
            entries.count,
            entries.reduce(0) {
                $0 + sortedSets(for: $1).count + (sessionDrafts[$1.id]?.values() == nil ? 0 : 1)
            }
        )
    }

    private func sortedSets(for entry: ExerciseEntry) -> [SetEntry] {
        observedSetEntries.filter { $0.exerciseEntry?.id == entry.id }
    }

    private func currentSummary(for entry: ExerciseEntry) -> String {
        let sets = sortedSets(for: entry)
        return sets.isEmpty
            ? "入力中"
            : WorkoutSetDisplayFormatter.summary(prefix: "今回", setEntries: sets)
    }

    private func previousSummary(for exercise: Exercise) -> String {
        guard
            let record = PreviousWorkoutRecordContent.find(
                for: exercise,
                in: session,
                sessions: observedSessions
            )
        else { return "記録なし" }
        return WorkoutSetDisplayFormatter.summary(prefix: "前回", setEntries: record.setEntries)
    }

    private func commitCurrentSetIfNeeded(for exerciseID: UUID) {
        guard let exercise = exercises.first(where: { $0.id == exerciseID }) else { return }

        let existingEntry = sortedEntries.first { $0.exercise?.id == exerciseID }
        let draft =
            existingEntry.map {
                draftStore.draft(for: $0.id, in: session.id)
            } ?? draftStore.pendingDraft(for: exerciseID, in: session.id)

        do {
            guard
                let committedEntry = try WorkoutExerciseService(context: modelContext)
                    .commitCurrentSetIfNeeded(draft: draft, for: exercise, in: session)
            else { return }

            if existingEntry != nil {
                draftStore.removeDraft(for: committedEntry.id, in: session.id)
            } else {
                draftStore.removePendingDraft(for: exerciseID, in: session.id)
            }
        } catch {
            errorTitle = "セットを保存できませんでした"
            errorMessage = error.localizedDescription
        }
    }

    private func requestFinish() {
        guard !isFinishing else { return }
        if !pendingExerciseDrafts.isEmpty {
            errorTitle = "未保存のセットがあります"
            errorMessage = "入力中の種目を開き、「セットを追加」を押すか入力を消してから終了してください。"
        } else if sessionDrafts.values.contains(where: { !$0.isEmpty && $0.values() == nil }) {
            errorTitle = "未追加のセットがあります"
            errorMessage = "重量と回数を正しく入力するか、入力を消してから終了してください。"
        } else if completionCounts.setCount == 0 {
            isConfirmingEmptyDiscard = true
        } else {
            isConfirmingFinish = true
        }
    }

    private func finishWorkout() {
        guard !isFinishing else { return }
        isFinishing = true
        defer { isFinishing = false }
        do {
            let summary = try WorkoutSessionService(context: modelContext).finish(
                session,
                drafts: sessionDrafts
            )
            reminderCoordinator.cancelReminder(workoutID: session.id)
            let achievements = PersonalRecordDetector.achievements(
                for: session,
                among: observedSessions
            )
            personalRecords = achievements
            completionInsightFacts = WorkoutInsightFactsBuilder.build(
                summary: summary,
                session: session,
                personalRecords: achievements,
                sessions: observedSessions
            )
            completionSummary = summary
            draftStore.removeAllDrafts(in: session.id)
        } catch {
            errorTitle = "ワークアウトを終了できませんでした"
            errorMessage = error.localizedDescription
        }
    }

    private func discardWorkout() {
        do {
            let workoutID = session.id
            try WorkoutSessionService(context: modelContext).discard(session)
            reminderCoordinator.cancelReminder(workoutID: workoutID)
            draftStore.removeAllDrafts(in: workoutID)
            onReturnHome()
        } catch {
            errorTitle = "ワークアウトを中止できませんでした"
            errorMessage = error.localizedDescription
        }
    }

    private func returnHomeAfterCompletion() {
        completionSummary = nil
        completionInsightFacts = nil
        personalRecords = []
        onReturnHome()
    }
}

private struct WorkoutExerciseListRow: View {
    let name: String
    let detail: String
    var showsDisclosureIndicator = true

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(name)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.primary)
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if showsDisclosureIndicator {
                Image(systemName: "chevron.forward")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}
