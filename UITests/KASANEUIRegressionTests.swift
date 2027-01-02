import XCTest

final class KASANEUIRegressionTests: XCTestCase {
    @MainActor
    func testOverviewTestBanner() {
        let app = launchApp(additionalArguments: ["--stub-overview-banner"])
        let labels = app.scrollViews.staticTexts.matching(identifier: "overview-ad-label")
        XCTAssertTrue(scrollToHittable(labels.firstMatch, in: app))
        XCTAssertEqual(labels.count, 1)
        XCTAssertTrue(app.staticTexts["テストバナー"].isHittable)
        XCTAssertFalse(app.otherElements["admob-testflight-debug-panel"].exists)
        let adInfo = app.buttons["この広告について・報告"]
        XCTAssertTrue(scrollToHittable(adInfo, in: app))
        adInfo.tap()
        XCTAssertTrue(app.staticTexts["不適切な広告を報告"].exists)
        XCTAssertTrue(app.links["メールで報告"].exists || app.buttons["メールで報告"].exists)
        app.buttons["閉じる"].tap()
        app.tabBars.buttons["ワークアウト"].tap()
        XCTAssertFalse(app.staticTexts["overview-ad-label"].exists)
        app.terminate()
        let disabledApp = launchApp(additionalArguments: ["--enable-admob-test-banner"])
        disabledApp.swipeUp()
        disabledApp.swipeUp()
        XCTAssertFalse(disabledApp.staticTexts["overview-ad-label"].exists)
        XCTAssertFalse(disabledApp.buttons["この広告について・報告"].exists)
    }

    /// フィードバックの外部リンクを設定に追加し、既存のサポート導線も維持する。
    @MainActor
    func testFeedbackFormLinkInSettings() throws {
        let app = launchApp()
        app.buttons["設定"].tap()

        let feedbackLink = app.descendants(matching: .any)["feedback-form-link"]
        XCTAssertTrue(feedbackLink.waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["サポート"].exists)
        XCTAssertTrue(app.staticTexts["プライバシーポリシー"].exists)
    }

    /// 記録ゼロの開始画面と種目ゼロのWorkoutにだけ説明を表示する。
    @MainActor
    func testWorkoutEmptyStateHintsFollowExistingRecords() throws {
        let app = launchApp()
        app.tabBars.buttons["ワークアウト"].tap()

        let startHint = app.staticTexts["workout-empty-start-hint"]
        XCTAssertTrue(startHint.waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["workout-start-button"].exists)

        app.buttons["workout-start-button"].tap()
        XCTAssertFalse(startHint.exists)
        let exerciseHint = app.staticTexts["workout-empty-exercise-hint"]
        XCTAssertTrue(exerciseHint.waitForExistence(timeout: 10))

        app.buttons["workout-body-part-chest"].tap()
        let benchPressID = "00000000-0000-4000-8000-000000000001"
        let available = app.buttons["available-exercise-\(benchPressID)"]
        XCTAssertTrue(available.waitForExistence(timeout: 5))
        available.tap()

        let weight = app.textFields["draft-weight-input-\(benchPressID)"]
        XCTAssertTrue(weight.waitForExistence(timeout: 10))
        weight.tap()
        weight.typeText("30")

        let reps = app.textFields["draft-reps-input-\(benchPressID)"]
        reps.tap()
        reps.typeText("10")
        let addSet = app.buttons["add-set-button-\(benchPressID)"]
        XCTAssertTrue(addSet.isEnabled)
        XCTAssertTrue(scrollToHittable(addSet, in: app))
        addSet.tap()

        app.navigationBars.buttons["ワークアウト"].tap()
        XCTAssertFalse(exerciseHint.exists)
        XCTAssertTrue(app.buttons["current-exercise-\(benchPressID)"].waitForExistence(timeout: 5))
    }

    /// 完了したWorkoutがあれば、開始前の説明は表示せずSmart Startを維持する。
    @MainActor
    func testWorkoutStartHintHiddenWithCompletedHistory() throws {
        let app = launchApp(additionalArguments: ["--fixture", "overview-recent-workouts"])
        app.tabBars.buttons["ワークアウト"].tap()
        XCTAssertTrue(app.buttons["workout-start-button"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.staticTexts["workout-empty-start-hint"].exists)
        XCTAssertTrue(app.staticTexts["最近のワークアウトから開始"].exists)
    }

    @MainActor
    func testDataManagementNavigationAndActions() throws {
        let app = launchApp()
        app.buttons["設定"].tap()

        let dataManagement = app.descendants(matching: .any)["data-management-link"]
        XCTAssertTrue(dataManagement.waitForExistence(timeout: 10))
        dataManagement.tap()

        XCTAssertTrue(app.navigationBars["データ管理"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.descendants(matching: .any)["icloud-backup-section"].exists)
        XCTAssertTrue(app.buttons["icloud-backup"].exists)
        XCTAssertTrue(app.buttons["icloud-restore"].exists)
        XCTAssertTrue(app.buttons["backup-export"].exists)
        XCTAssertTrue(app.buttons["backup-import"].exists)
    }

    /// カレンダーの日付から詳細を開き、概要へ戻れることを確認する。
    @MainActor
    func testOverviewCalendarDayOpensDetail() throws {
        let app = launchApp(additionalArguments: ["--fixture", "overview-recent-workouts"])
        let recentRow = app.buttons["overview-calendar-day-5"]
        XCTAssertTrue(scrollToHittable(recentRow, in: app))
        recentRow.tap()
        XCTAssertTrue(
            app.descendants(matching: .any)["workout-detail-view"].waitForExistence(timeout: 10)
        )

        app.navigationBars["ワークアウト詳細"].buttons["概要"].tap()
        XCTAssertTrue(app.navigationBars["概要"].waitForExistence(timeout: 10))
    }

    /// 同日複数件だけが表示され、各詳細から戻った後も日付フィルタを保つ。
    @MainActor
    func testOverviewCalendarMultipleWorkoutsAndAllHistory() throws {
        let app = launchApp(additionalArguments: ["--fixture", "overview-calendar"])
        let day = app.buttons["overview-calendar-day-5"]
        XCTAssertTrue(scrollToHittable(day, in: app))
        XCTAssertEqual(day.value as? String, "トレーニング2件")
        day.tap()
        XCTAssertTrue(app.navigationBars["履歴"].waitForExistence(timeout: 10))
        let ids = [overviewNewestSessionID, "40000000-0000-4000-8000-000000000007"]
        let rows = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "workout-history-row-"))
        XCTAssertEqual(rows.count, 2)
        for id in ids {
            app.buttons["workout-history-row-\(id)"].tap()
            XCTAssertTrue(app.descendants(matching: .any)["workout-detail-view"].waitForExistence(timeout: 10))
            app.navigationBars["ワークアウト詳細"].buttons["履歴"].tap()
            XCTAssertTrue(app.navigationBars["履歴"].waitForExistence(timeout: 10))
            XCTAssertEqual(rows.count, 2)
        }
        app.navigationBars["履歴"].buttons["概要"].tap()
        let all = app.buttons["overview-all-workouts"]
        XCTAssertTrue(scrollToHittable(all, in: app))
        all.tap()
        XCTAssertTrue(app.navigationBars["履歴"].waitForExistence(timeout: 10))
        XCTAssertEqual(rows.count, 6)
    }

    /// 未実施日は操作できず、空の概要からも全件履歴へ移動できる。
    @MainActor
    func testOverviewCalendarEmptyHistory() throws {
        let app = launchApp()
        let all = app.buttons["overview-all-workouts"]
        XCTAssertTrue(scrollToHittable(all, in: app))
        XCTAssertFalse(
            app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "overview-calendar-day-")).firstMatch
                .exists)
        XCTAssertFalse(app.staticTexts["最近のワークアウト"].exists)
        all.tap()
        XCTAssertTrue(app.staticTexts["履歴がありません"].waitForExistence(timeout: 10))
    }

    /// 検索結果の詳細を表示した後も検索語を保持することを確認する。
    @MainActor
    func testOverviewSearchKeepsQueryAfterViewingDetail() throws {
        let app = launchApp(additionalArguments: ["--fixture", "overview-recent-workouts"])
        let searchButton = app.buttons["検索"]
        XCTAssertTrue(searchButton.waitForExistence(timeout: 10))
        searchButton.tap()

        let searchField = app.searchFields["種目名を検索"]
        XCTAssertTrue(searchField.waitForExistence(timeout: 10))
        searchField.tap()
        searchField.typeText("デッドリフト")

        let oldestSearchRow = app.buttons[
            "workout-search-result-row-\(overviewOldestSessionID)"
        ]
        XCTAssertTrue(oldestSearchRow.waitForExistence(timeout: 10))
        oldestSearchRow.tap()
        XCTAssertTrue(
            app.descendants(matching: .any)["workout-detail-view"].waitForExistence(timeout: 10)
        )

        let searchBackButton = app.navigationBars["ワークアウト詳細"].buttons["検索"]
        XCTAssertTrue(searchBackButton.waitForExistence(timeout: 10))
        searchBackButton.tap()
        XCTAssertTrue(searchField.waitForExistence(timeout: 10))
        XCTAssertEqual(searchField.value as? String, "デッドリフト")
    }

    /// 履歴のスワイプ削除後は、対象ワークアウトが一覧から消えることを確認する。
    @MainActor
    func testCompletedWorkoutDeletionFlow() throws {
        let app = launchApp(additionalArguments: ["--fixture", "overview-recent-workouts"])

        let showAllButton = app.buttons["overview-all-workouts"]
        XCTAssertTrue(scrollToHittable(showAllButton, in: app))
        XCTAssertEqual(showAllButton.label, "すべての履歴を見る")
        showAllButton.tap()
        XCTAssertTrue(app.navigationBars["履歴"].waitForExistence(timeout: 10))

        let historyRow = app.buttons["workout-history-row-\(overviewOldestSessionID)"]
        XCTAssertTrue(historyRow.waitForExistence(timeout: 10))
        historyRow.swipeLeft()
        let swipeDeleteButton = app.buttons["delete-workout-\(overviewOldestSessionID)"]
        XCTAssertTrue(swipeDeleteButton.waitForExistence(timeout: 5))
        swipeDeleteButton.tap()

        app.buttons["削除"].tap()

        XCTAssertTrue(app.navigationBars["履歴"].waitForExistence(timeout: 10))
        XCTAssertFalse(historyRow.exists)
    }

    /// カードの削除キャンセルと、最後の履歴を削除した後のEmpty Stateを確認する。
    @MainActor
    func testHistoryCardsDeletionCancellationAndEmptyState() throws {
        let app = launchApp(additionalArguments: ["--fixture", "workout-history"])
        let showAll = app.buttons["overview-all-workouts"]
        XCTAssertTrue(scrollToHittable(showAll, in: app))
        XCTAssertEqual(showAll.label, "すべての履歴を見る")
        showAll.tap()
        let firstRow = app.buttons["workout-history-row-\(historySessionID)"]
        XCTAssertTrue(firstRow.waitForExistence(timeout: 10))
        let historyRows = app.buttons.matching(
            NSPredicate(format: "identifier BEGINSWITH %@", "workout-history-row-")
        )
        let originalCount = historyRows.count
        // スワイプ操作のボタンとは区別して、確認側の「削除」を待つ。
        let confirmationDelete = app.buttons.matching(
            NSPredicate(format: "label == %@ AND NOT (identifier BEGINSWITH %@)", "削除", "delete-workout-")
        ).firstMatch
        firstRow.swipeLeft()
        app.buttons["delete-workout-\(historySessionID)"].tap()
        guard confirmationDelete.waitForExistence(timeout: 5) else {
            XCTFail("削除確認が表示されませんでした")
            return
        }
        let cancel = app.buttons["キャンセル"]
        if cancel.waitForExistence(timeout: 2) {
            cancel.tap()
        } else {
            // Popover表示では、確認領域から離れた画面左下をタップして閉じる。
            app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.05, dy: 0.9)).tap()
        }
        XCTAssertTrue(confirmationDelete.waitForNonExistence(timeout: 5))
        XCTAssertTrue(firstRow.exists)
        XCTAssertEqual(historyRows.count, originalCount)

        for _ in 0..<originalCount {
            let row = app.buttons.matching(
                NSPredicate(format: "identifier BEGINSWITH %@", "workout-history-row-")
            ).firstMatch
            XCTAssertTrue(row.waitForExistence(timeout: 5))
            let identifier = row.identifier.replacingOccurrences(of: "workout-history-row-", with: "")
            let deletedRow = app.buttons["workout-history-row-\(identifier)"]
            row.swipeLeft()
            app.buttons["delete-workout-\(identifier)"].tap()
            XCTAssertTrue(confirmationDelete.waitForExistence(timeout: 5))
            confirmationDelete.tap()
            XCTAssertTrue(deletedRow.waitForNonExistence(timeout: 5))
        }
        XCTAssertTrue(app.staticTexts["履歴がありません"].waitForExistence(timeout: 5))
    }

    /// 不正なSet入力を保存できず、Workoutの中止前に確認が表示されることを確認する。
    @MainActor
    func testWorkoutValidationAndCancellationConfirmation() throws {
        let app = launchApp(additionalArguments: ["--fixture", "workout-set-layout"])
        app.tabBars.buttons["ワークアウト"].tap()
        let currentExercise = app.buttons["current-exercise-\(workoutSeatedRowExerciseID)"]
        XCTAssertTrue(currentExercise.waitForExistence(timeout: 10))
        currentExercise.tap()

        let weightInput = app.textFields["draft-weight-input-\(workoutSeatedRowEntryID)"]
        XCTAssertTrue(weightInput.waitForExistence(timeout: 10))
        weightInput.tap()
        weightInput.typeText("12.34")
        app.buttons["次へ"].tap()
        app.buttons["完了"].tap()

        let validationMessage = app.staticTexts["draft-validation-message"]
        XCTAssertTrue(validationMessage.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["add-set-button-\(workoutSeatedRowEntryID)"].isEnabled)

        let repsInput = app.textFields["draft-reps-input-\(workoutSeatedRowEntryID)"]
        XCTAssertTrue(repsInput.waitForExistence(timeout: 5))
        repsInput.tap()
        repsInput.typeText("1")
        app.buttons["完了"].tap()
        XCTAssertTrue(validationMessage.waitForNonExistence(timeout: 5))

        app.navigationBars.buttons["ワークアウト"].tap()
        let moreButton = app.buttons["その他"]
        XCTAssertTrue(moreButton.waitForExistence(timeout: 10))
        moreButton.tap()
        let cancelWorkoutButton = app.buttons["ワークアウトを中止"]
        XCTAssertTrue(cancelWorkoutButton.waitForExistence(timeout: 5))
        cancelWorkoutButton.tap()

        XCTAssertTrue(
            app.staticTexts["このワークアウトの記録は削除され、元に戻せません。"]
                .waitForExistence(timeout: 5)
        )
        XCTAssertTrue(app.buttons["中止する"].exists)
    }

    /// 入力済みの重量・回数を左側から選んでも、末尾から削除できることを確認する。
    @MainActor
    func testWorkoutSetInputsPlaceCursorAtEndOnFocus() {
        let app = launchApp(additionalArguments: ["--fixture", "workout-set-layout"])
        app.tabBars.buttons["ワークアウト"].tap()
        app.buttons["current-exercise-\(workoutSeatedRowExerciseID)"].tap()

        let draftWeight = app.textFields["draft-weight-input-\(workoutSeatedRowEntryID)"]
        let draftReps = app.textFields["draft-reps-input-\(workoutSeatedRowEntryID)"]
        let backspace = XCUIKeyboardKey.delete.rawValue
        XCTAssertTrue(draftWeight.waitForExistence(timeout: 10))
        draftWeight.tap()
        draftWeight.typeText("32.5")
        app.buttons["次へ"].tap()
        draftReps.typeText("123")

        tapLeftSide(of: draftWeight)
        draftWeight.typeText(backspace)
        XCTAssertEqual(draftWeight.value as? String, "32.")
        draftWeight.typeText(backspace)
        XCTAssertEqual(draftWeight.value as? String, "32")

        tapLeftSide(of: draftWeight)
        draftWeight.typeText("4")
        XCTAssertEqual(draftWeight.value as? String, "432")

        tapLeftSide(of: draftReps)
        draftReps.typeText(backspace)
        XCTAssertEqual(draftReps.value as? String, "12")

        draftWeight.tap()
        app.buttons["次へ"].tap()
        draftReps.typeText(backspace)
        XCTAssertEqual(draftReps.value as? String, "1")
        app.buttons["完了"].tap()

        let savedWeight = app.textFields["セット1の重量kg"]
        let savedReps = app.textFields["セット1の回数"]
        XCTAssertEqual(savedWeight.value as? String, "40")
        XCTAssertEqual(savedReps.value as? String, "10")
        tapLeftSide(of: savedWeight)
        savedWeight.typeText(backspace)
        XCTAssertEqual(savedWeight.value as? String, "4")
        tapLeftSide(of: savedReps)
        savedReps.typeText(backspace)
        XCTAssertEqual(savedReps.value as? String, "1")
    }

    /// 履歴詳細から日付編集とSet編集を開き、重量と回数を末尾から削除できることを確認する。
    @MainActor
    func testWorkoutHistoryEditingEntryPoints() throws {
        let app = launchApp(additionalArguments: ["--fixture", "workout-history"])
        let showAll = app.buttons["overview-all-workouts"]
        XCTAssertTrue(scrollToHittable(showAll, in: app))
        showAll.tap()

        let historyRow = app.buttons["workout-history-row-\(historySessionID)"]
        XCTAssertTrue(historyRow.waitForExistence(timeout: 10))
        historyRow.tap()

        let detailView = app.descendants(matching: .any)["workout-detail-view"]
        XCTAssertTrue(detailView.waitForExistence(timeout: 10))
        let moreButton = app.buttons["その他"]
        XCTAssertTrue(moreButton.waitForExistence(timeout: 5))
        moreButton.tap()
        let dateEditButton = app.buttons["edit-workout-dates"]
        XCTAssertTrue(dateEditButton.waitForExistence(timeout: 5))
        dateEditButton.tap()

        XCTAssertTrue(
            app.descendants(matching: .any)["workout-date-edit-view"].waitForExistence(
                timeout: 10
            )
        )
        XCTAssertTrue(app.descendants(matching: .any)["workout-start-date-input"].exists)
        XCTAssertTrue(app.descendants(matching: .any)["workout-end-date-input"].exists)
        XCTAssertTrue(app.descendants(matching: .any)["workout-date-duration"].exists)
        XCTAssertFalse(app.buttons["save-workout-dates"].isEnabled)

        app.buttons["キャンセル"].tap()
        XCTAssertTrue(detailView.waitForExistence(timeout: 10))
        let editButton = app.buttons["編集"]
        XCTAssertTrue(editButton.waitForExistence(timeout: 10))
        editButton.tap()

        XCTAssertTrue(
            app.descendants(matching: .any)["workout-detail-edit-mode"].waitForExistence(
                timeout: 10
            )
        )
        let weight = app.textFields.matching(
            NSPredicate(format: "identifier BEGINSWITH %@", "history-edit-weight-input-")
        ).firstMatch
        let reps = app.textFields.matching(
            NSPredicate(format: "identifier BEGINSWITH %@", "history-edit-reps-input-")
        ).firstMatch
        XCTAssertTrue(app.buttons["保存"].exists)
        XCTAssertTrue(app.buttons["キャンセル"].exists)
        let backspace = XCUIKeyboardKey.delete.rawValue
        XCTAssertEqual(weight.value as? String, "40")
        XCTAssertEqual(reps.value as? String, "10")
        tapLeftSide(of: weight)
        weight.typeText(backspace)
        XCTAssertEqual(weight.value as? String, "4")
        tapLeftSide(of: reps)
        reps.typeText(backspace)
        XCTAssertEqual(reps.value as? String, "1")
    }

    @MainActor
    private func tapLeftSide(of field: XCUIElement) {
        field.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: 0.5)).tap()
    }

    /// 未記録の種目で履歴候補から3セットを追加し、空の入力欄を残して終了する。
    @MainActor
    func testWorkoutCandidatesRecordThreeSetsAndAllowCompletion() {
        let app = openWorkoutCandidateExercise()
        let keyboard = app.keyboards.firstMatch
        let firstWeight = app.textFields["セット1の重量kg"]
        XCTAssertTrue(firstWeight.waitForExistence(timeout: 5))
        firstWeight.tap()
        XCTAssertTrue(keyboard.waitForExistence(timeout: 5))
        let weight = app.buttons["weight-suggestion-54"]
        let reps = app.buttons["rep-suggestion-15"]
        XCTAssertTrue(weight.waitForExistence(timeout: 5))
        XCTAssertEqual(
            app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "weight-suggestion-")).count,
            4
        )
        XCTAssertLessThan(app.buttons["weight-suggestion-50"].frame.minX, weight.frame.minX)

        for number in 1...3 {
            weight.tap()
            XCTAssertTrue(reps.waitForExistence(timeout: 5))
            XCTAssertEqual(app.textFields["セット\(number)の重量kg"].value as? String, "54")
            XCTAssertTrue(keyboard.exists)
            if number == 1 {
                XCTAssertEqual(
                    app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "rep-suggestion-")).count,
                    4
                )
                XCTAssertLessThan(app.buttons["rep-suggestion-10"].frame.minX, reps.frame.minX)
            }

            reps.tap()
            XCTAssertTrue(weight.waitForExistence(timeout: 5))
            XCTAssertTrue(keyboard.exists)
            XCTAssertEqual(app.textFields["セット\(number)の回数"].value as? String, "15")
            let nextWeight = app.textFields["セット\(number + 1)の重量kg"]
            XCTAssertEqual(nextWeight.value as? String, "0")
            XCTAssertTrue(nextWeight.isHittable)
        }
        XCTAssertEqual(app.textFields["セット4の回数"].value as? String, "0")
        let attachment = XCTAttachment(screenshot: takeStableScreenshot(app))
        attachment.name = "workout-candidates-after-three-sets"
        attachment.lifetime = .keepAlways
        add(attachment)

        app.navigationBars.buttons["ワークアウト"].tap()
        app.buttons["終了"].tap()
        let save = app.buttons["終了して保存"]
        XCTAssertTrue(save.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["記録済み: 1種目・3セット"].exists)
        save.tap()
        XCTAssertTrue(app.staticTexts["今日も積み重ねました"].waitForExistence(timeout: 10))
    }

    @MainActor
    func testWorkoutRepsCandidateKeepsInvalidDraftAndRepeatedTapsSaveOnlyOneSet() {
        let app = openWorkoutCandidateExercise()
        let pendingReps = app.textFields["セット1の回数"]
        XCTAssertTrue(pendingReps.waitForExistence(timeout: 5))
        pendingReps.tap()
        let reps = app.buttons["rep-suggestion-15"]
        XCTAssertTrue(reps.waitForExistence(timeout: 5))
        reps.tap()
        XCTAssertTrue(app.staticTexts["draft-validation-message"].waitForExistence(timeout: 5))
        XCTAssertEqual(pendingReps.value as? String, "15")
        XCTAssertTrue(reps.exists)
        XCTAssertFalse(app.textFields["セット2の重量kg"].exists)

        app.textFields["セット1の重量kg"].tap()
        let weight = app.buttons["weight-suggestion-54"]
        XCTAssertTrue(weight.waitForExistence(timeout: 5))
        weight.tap()
        XCTAssertTrue(reps.waitForExistence(timeout: 5))
        reps.doubleTap()
        XCTAssertTrue(app.textFields["セット2の重量kg"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.textFields["セット1の回数"].value as? String, "15")
        XCTAssertFalse(app.textFields["セット3の重量kg"].exists)
    }

    /// 確定済みセットの候補は値だけを変更し、既存の「完了」で保存する。
    @MainActor
    func testWorkoutCandidatesAllowEditingSavedSetWithoutAddingAnother() {
        let app = launchApp(additionalArguments: ["--fixture", "workout-set-layout"])
        app.tabBars.buttons["ワークアウト"].tap()
        app.buttons["current-exercise-\(workoutSeatedRowExerciseID)"].tap()

        let weight = app.textFields["セット1の重量kg"]
        let reps = app.textFields["セット1の回数"]
        XCTAssertTrue(weight.waitForExistence(timeout: 5))
        weight.tap()
        let weightCandidate = app.buttons["weight-suggestion-50"]
        XCTAssertTrue(weightCandidate.waitForExistence(timeout: 5))
        weightCandidate.tap()
        XCTAssertEqual(weight.value as? String, "50")
        XCTAssertTrue(weightCandidate.exists)

        reps.tap()
        let repsCandidate = app.buttons["rep-suggestion-12"]
        XCTAssertTrue(repsCandidate.waitForExistence(timeout: 5))
        repsCandidate.tap()
        XCTAssertEqual(reps.value as? String, "12")
        XCTAssertTrue(repsCandidate.exists)
        XCTAssertTrue(app.buttons["次へ"].exists)
        app.buttons["完了"].tap()

        app.navigationBars.buttons["ワークアウト"].tap()
        app.buttons["current-exercise-\(workoutSeatedRowExerciseID)"].tap()
        XCTAssertTrue(weight.waitForExistence(timeout: 5))
        XCTAssertEqual(weight.value as? String, "50")
        XCTAssertEqual(reps.value as? String, "12")
        XCTAssertEqual(app.textFields["セット4の重量kg"].value as? String, "0")
        XCTAssertFalse(app.textFields["セット5の重量kg"].exists)
    }

    @MainActor
    private func openWorkoutCandidateExercise() -> XCUIApplication {
        let app = launchApp(additionalArguments: ["--fixture", "workout-candidate-entry"])
        app.tabBars.buttons["ワークアウト"].tap()
        let searchButton = app.buttons["workout-exercise-search-button"]
        XCTAssertTrue(scrollToHittable(searchButton, in: app))
        searchButton.tap()
        let search = app.textFields["workout-exercise-search-field"]
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap()
        search.typeText("ショルダー")
        let exercise = app.buttons["available-exercise-\(workoutShoulderPressExerciseID)"]
        XCTAssertTrue(exercise.waitForExistence(timeout: 5))
        exercise.tap()
        return app
    }

    @MainActor
    func testWorkoutCompletionWithoutImprovementOmitsInsight() throws {
        let app = launchApp(additionalArguments: [
            "--fixture", "workout-insight-no-improvement", "--workout-insight-fixture",
        ])
        app.tabBars.buttons["ワークアウト"].tap()
        app.buttons["終了"].tap()
        XCTAssertTrue(app.buttons["終了して保存"].waitForExistence(timeout: 5))
        app.buttons["終了して保存"].tap()

        XCTAssertTrue(app.staticTexts["今日も積み重ねました"].waitForExistence(timeout: 10))
        RunLoop.current.run(until: Date().addingTimeInterval(0.8))
        XCTAssertFalse(app.descendants(matching: .any)["workout-insight-card"].exists)
        XCTAssertTrue(app.buttons["完了"].isEnabled)
    }

    /// Foundation Modelsを呼ばず、固定解析結果の確認・修正・一括追加を検証する。
    @MainActor
    func testWorkoutAIQuickInputReviewAndApply() throws {
        let app = launchApp(additionalArguments: [
            "--fixture", "workout-set-layout", "--workout-ai-fixture",
        ])
        app.tabBars.buttons["ワークアウト"].tap()
        let quickInputButton = app.buttons["workout-ai-quick-input-button"]
        XCTAssertTrue(scrollToHittable(quickInputButton, in: app))
        quickInputButton.tap()

        let input = app.descendants(matching: .any)["workout-ai-input-text"]
        XCTAssertTrue(input.waitForExistence(timeout: 10))
        input.tap()
        input.typeText("チェストプレス30kgを10回3セット。ラットプル18kgを12回3セット。")
        app.buttons["workout-ai-analyze-button"].tap()

        XCTAssertTrue(
            app.descendants(matching: .any)["workout-ai-review"].waitForExistence(timeout: 10)
        )
        XCTAssertEqual(app.staticTexts.matching(identifier: "チェストプレス").count, 1)
        XCTAssertEqual(app.staticTexts.matching(identifier: "ラットプルダウン").count, 1)
        XCTAssertEqual(app.textFields.matching(NSPredicate(format: "label CONTAINS 'の回数'")).count, 6)
        XCTAssertFalse(app.tabBars.firstMatch.exists)
        XCTAssertTrue(app.buttons["workout-ai-apply-button"].exists)

        let firstReps = app.textFields["セット1の回数"].firstMatch
        XCTAssertTrue(firstReps.waitForExistence(timeout: 5))
        firstReps.tap()
        firstReps.typeText(String(XCUIKeyboardKey.delete.rawValue) + "9")
        app.buttons["完了"].tap()

        let applyButton = app.buttons["workout-ai-apply-button"]
        XCTAssertTrue(applyButton.isEnabled)
        applyButton.tap()

        XCTAssertTrue(app.navigationBars["ワークアウト"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["チェストプレス"].exists)
        XCTAssertTrue(app.staticTexts["ラットプルダウン"].exists)
    }

    /// AI Draftへ空のSetを追加し、入力後の一括反映を検証する。
    @MainActor
    func testWorkoutAIQuickInputAddsSetBeforeApply() throws {
        let app = launchAIQuickInputReview()
        let originalWeightCount = app.textFields.matching(
            NSPredicate(format: "label CONTAINS 'の重量kg'")
        ).count

        let addSet = app.buttons.matching(NSPredicate(format: "label == 'セットを追加'")).firstMatch
        XCTAssertTrue(addSet.waitForExistence(timeout: 5))
        addSet.tap()

        let weightFields = app.textFields.matching(NSPredicate(format: "label CONTAINS 'の重量kg'"))
        XCTAssertEqual(weightFields.count, originalWeightCount + 1)
        let weight = weightFields.element(boundBy: 3)
        XCTAssertTrue(weight.waitForExistence(timeout: 5))
        weight.typeText("35")
        XCTAssertEqual(weight.value as? String, "35")
        app.buttons["次へ"].tap()
        let repsFields = app.textFields.matching(NSPredicate(format: "label CONTAINS 'の回数'"))
        repsFields.element(boundBy: 3).typeText("8")
        app.buttons["完了"].tap()
        app.buttons["workout-ai-apply-button"].tap()

        XCTAssertTrue(app.navigationBars["ワークアウト"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["チェストプレス"].exists)
    }

    /// AI Draftへ既存Catalogの種目とSetを追加してから一括反映できることを検証する。
    @MainActor
    func testWorkoutAIQuickInputAddsExerciseBeforeApply() throws {
        let app = launchAIQuickInputReview()
        let addSetButtons = app.buttons.matching(
            NSPredicate(
                format: "identifier BEGINSWITH %@",
                "workout-ai-add-set-"
            )
        )
        let existingAddSetIDs = Set(
            addSetButtons.allElementsBoundByIndex.map(\.identifier)
        )

        let addExerciseButton = app.descendants(matching: .any)["workout-ai-add-exercise-button"]
        XCTAssertTrue(addExerciseButton.waitForExistence(timeout: 5))
        addExerciseButton.tap()
        let exerciseChoice = app.descendants(matching: .any)["デッドリフト"]
        XCTAssertTrue(exerciseChoice.waitForExistence(timeout: 5))
        exerciseChoice.tap()
        XCTAssertTrue(app.staticTexts["デッドリフト"].waitForExistence(timeout: 5))

        let addSetDeadline = Date().addingTimeInterval(5)
        while addSetButtons.count != existingAddSetIDs.count + 1, Date() < addSetDeadline {
            RunLoop.current.run(until: Date().addingTimeInterval(0.05))
        }
        let newAddSetButton = try XCTUnwrap(
            addSetButtons.allElementsBoundByIndex.first {
                !existingAddSetIDs.contains($0.identifier)
            }
        )
        var scrollAttempts = 0
        while !newAddSetButton.isHittable && scrollAttempts < 4 {
            app.swipeUp()
            scrollAttempts += 1
        }
        XCTAssertTrue(
            newAddSetButton.isHittable,
            "追加したExerciseのセット追加ボタンが操作可能になること"
        )

        let weightFields = app.textFields.matching(
            NSPredicate(
                format: "identifier BEGINSWITH %@",
                "workout-ai-weight-"
            )
        )
        let existingWeightIDs = Set(
            weightFields.allElementsBoundByIndex.map(\.identifier)
        )
        app.swipeUp()
        newAddSetButton.tap()

        let weightDeadline = Date().addingTimeInterval(5)
        while weightFields.count != existingWeightIDs.count + 1, Date() < weightDeadline {
            RunLoop.current.run(until: Date().addingTimeInterval(0.05))
        }
        XCTAssertEqual(
            weightFields.count,
            7,
            "Set追加後、重量入力欄が6個から7個へ増えること"
        )
        guard weightFields.count == 7 else { return }
        let newWeight = try XCTUnwrap(
            weightFields.allElementsBoundByIndex.first {
                !existingWeightIDs.contains($0.identifier)
            }
        )
        XCTAssertTrue(newWeight.waitForExistence(timeout: 5))
        newWeight.typeText("60")

        let setID = newWeight.identifier.replacingOccurrences(
            of: "workout-ai-weight-",
            with: ""
        )
        let reps = app.textFields["workout-ai-reps-\(setID)"]
        app.buttons["次へ"].tap()
        XCTAssertTrue(reps.waitForExistence(timeout: 5))
        reps.typeText("5")
        app.buttons["完了"].tap()
        app.buttons["workout-ai-apply-button"].tap()

        XCTAssertTrue(app.navigationBars["ワークアウト"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.staticTexts.matching(identifier: "デッドリフト").count, 1)

        let toggle = app.buttons["workout-current-exercises-toggle"]
        for _ in 0..<4 {
            if toggle.isHittable { break }
            app.swipeDown()
        }
        XCTAssertTrue(toggle.isHittable)
        XCTAssertEqual(toggle.label, "すべて表示（4種目）")
        let hiddenExercise = app.buttons["current-exercise-\(workoutNoPreviousExerciseID)"]
        XCTAssertFalse(hiddenExercise.exists)
        toggle.tap()
        XCTAssertEqual(toggle.label, "折りたたむ")
        XCTAssertTrue(hiddenExercise.waitForExistence(timeout: 5))
        hiddenExercise.tap()
        XCTAssertTrue(app.textFields["draft-weight-input-\(workoutNoPreviousEntryID)"].waitForExistence(timeout: 5))
        app.navigationBars.buttons["ワークアウト"].tap()
        XCTAssertTrue(toggle.waitForExistence(timeout: 5))
        XCTAssertEqual(toggle.label, "折りたたむ")
        XCTAssertTrue(hiddenExercise.exists)
        toggle.tap()
        XCTAssertEqual(toggle.label, "すべて表示（4種目）")
        XCTAssertFalse(hiddenExercise.exists)
    }

    /// Foundation Modelsを呼ばず、分類済み解析エラーのAlert文言を検証する。
    @MainActor
    func testWorkoutAIQuickInputShowsClassifiedError() throws {
        let app = launchApp(additionalArguments: [
            "--fixture", "workout-set-layout", "--workout-ai-fixture",
            "--workout-ai-error-fixture",
        ])
        app.tabBars.buttons["ワークアウト"].tap()
        let quickInput = app.buttons["workout-ai-quick-input-button"]
        XCTAssertTrue(scrollToHittable(quickInput, in: app))
        quickInput.tap()

        let input = app.descendants(matching: .any)["workout-ai-input-text"]
        XCTAssertTrue(input.waitForExistence(timeout: 10))
        input.tap()
        input.typeText("チェストプレス30kgを10回3セット。")
        app.buttons["workout-ai-analyze-button"].tap()

        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 5))

        XCTAssertTrue(app.alerts["AI入力を完了できませんでした"].waitForExistence(timeout: 10))
        XCTAssertTrue(
            app.staticTexts["AIを一時的に利用できません。少し待ってから再度お試しください。"].exists
        )
    }

    @MainActor
    func testOverviewPreviousMonthNavigation() throws {
        let app = launchApp(additionalArguments: ["--fixture", "overview-previous-month"])

        XCTAssertTrue(app.descendants(matching: .any)["overview-workout-count"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.staticTexts["最近のワークアウト"].exists)
        XCTAssertTrue(app.staticTexts["デッドリフト"].exists)
        let monthSelector = app.descendants(matching: .any)["overview-month-selector"]
        XCTAssertTrue(monthSelector.exists)
        XCTAssertEqual(monthSelector.value as? String, "2026年9月")
        monthSelector.tap()

        let currentMonth = app.buttons["overview-month-option-2026-9"]
        let previousMonth = app.buttons["overview-month-option-2026-8"]
        XCTAssertTrue(currentMonth.waitForExistence(timeout: 5))
        XCTAssertTrue(previousMonth.exists)
        XCTAssertEqual(currentMonth.value as? String, "選択中")
        XCTAssertEqual(previousMonth.value as? String, "未選択")
        XCTAssertEqual(currentMonth.frame.minX, previousMonth.frame.minX, accuracy: 1)
        XCTAssertEqual(currentMonth.frame.width, previousMonth.frame.width, accuracy: 1)

        previousMonth.tap()
        XCTAssertTrue(previousMonth.waitForNonExistence(timeout: 5))
        XCTAssertFalse(currentMonth.exists)
        XCTAssertEqual(monthSelector.value as? String, "2026年8月")
        XCTAssertTrue(
            app.descendants(matching: .any)["overview-workout-count"]
                .waitForExistence(timeout: 5)
        )
        let workoutCount = app.descendants(matching: .any)["overview-workout-count"]
        let countUpdated = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "value == %@", "2回"), object: workoutCount
        )
        XCTAssertEqual(XCTWaiter.wait(for: [countUpdated], timeout: 5), .completed)
        XCTAssertTrue(
            app.descendants(matching: .any)["overview-monthly-insight-card"].waitForExistence(
                timeout: 10
            )
        )

        monthSelector.tap()
        let selectedPreviousMonth = app.buttons["overview-month-option-2026-8"]
        XCTAssertTrue(selectedPreviousMonth.waitForExistence(timeout: 5))
        XCTAssertEqual(
            selectedPreviousMonth.value as? String,
            "選択中"
        )
        XCTAssertEqual(
            app.buttons["overview-month-option-2026-9"].value as? String,
            "未選択"
        )
        selectedPreviousMonth.tap()
        XCTAssertTrue(selectedPreviousMonth.waitForNonExistence(timeout: 5))
    }

    @MainActor
    func testWorkoutCompletionInsightAppears() throws {
        let app = launchApp(additionalArguments: [
            "--fixture", "workout-set-layout", "--workout-insight-fixture",
        ])
        app.tabBars.buttons["ワークアウト"].tap()
        app.buttons["終了"].tap()
        XCTAssertTrue(app.buttons["終了して保存"].waitForExistence(timeout: 5))
        app.buttons["終了して保存"].tap()

        XCTAssertTrue(app.staticTexts["NEW RECORD"].waitForExistence(timeout: 10))
        app.buttons["personal-record-continue-button"].tap()
        let insightCard = app.descendants(matching: .any)["workout-insight-card"]
        XCTAssertTrue(insightCard.waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["完了"].isEnabled)
    }

    @MainActor
    func testPersonalRecordCompletionNavigation() throws {
        for appearance in ["light", "dark"] {
            let app = launchApp(
                additionalArguments: [
                    "--fixture", "personal-record", "-AppleInterfaceStyle", appearance,
                ]
            )
            app.tabBars.buttons["ワークアウト"].tap()
            app.buttons["終了"].tap()
            XCTAssertTrue(app.buttons["終了して保存"].waitForExistence(timeout: 5))
            app.buttons["終了して保存"].tap()

            XCTAssertTrue(app.staticTexts["NEW RECORD"].waitForExistence(timeout: 10))
            XCTAssertTrue(app.staticTexts["レッグプレス"].exists)
            XCTAssertTrue(app.staticTexts["72.00 kg"].exists)
            XCTAssertTrue(app.staticTexts["Previous"].exists)
            XCTAssertTrue(app.staticTexts["前回より +9.00 kg"].exists)
            XCTAssertFalse(app.tabBars.buttons["ワークアウト"].exists)

            app.buttons["personal-record-continue-button"].tap()
            XCTAssertTrue(app.staticTexts["今日も積み重ねました"].waitForExistence(timeout: 10))
            app.terminate()
        }
    }

    @MainActor
    func testWorkoutPreviousRecordState() throws {
        let app = launchApp(additionalArguments: ["--fixture", "workout-set-layout"])

        app.tabBars.buttons["ワークアウト"].tap()
        app.buttons["current-exercise-\(workoutSeatedRowExerciseID)"].tap()

        app.swipeUp()

        let previousRecord = app.descendants(matching: .any)[
            "previous-workout-record-\(workoutSeatedRowExerciseID)"
        ]
        XCTAssertTrue(previousRecord.waitForExistence(timeout: 10))
        for order in 0..<3 {
            XCTAssertTrue(
                app.descendants(matching: .any)[
                    "previous-set-row-\(workoutSeatedRowExerciseID)-\(order)"
                ].exists
            )
        }

        app.navigationBars.buttons["ワークアウト"].tap()
        app.buttons["current-exercise-\(workoutNoPreviousExerciseID)"].tap()
        let noPreviousWeightInput = app.textFields["draft-weight-input-\(workoutNoPreviousEntryID)"]
        XCTAssertTrue(noPreviousWeightInput.waitForExistence(timeout: 10))
        XCTAssertFalse(
            app.descendants(matching: .any)[
                "previous-workout-record-\(workoutNoPreviousExerciseID)"
            ].exists
        )
    }

    @MainActor
    private func launchAIQuickInputReview() -> XCUIApplication {
        let app = launchApp(additionalArguments: [
            "--fixture", "workout-set-layout", "--workout-ai-fixture",
        ])
        app.tabBars.buttons["ワークアウト"].tap()
        let quickInput = app.buttons["workout-ai-quick-input-button"]
        XCTAssertTrue(scrollToHittable(quickInput, in: app))
        quickInput.tap()
        let input = app.descendants(matching: .any)["workout-ai-input-text"]
        XCTAssertTrue(input.waitForExistence(timeout: 10))
        input.tap()
        input.typeText("チェストプレス30kgを10回3セット。ラットプル18kgを12回3セット。")
        app.buttons["workout-ai-analyze-button"].tap()
        XCTAssertTrue(
            app.descendants(matching: .any)["workout-ai-review"].waitForExistence(timeout: 10)
        )
        return app
    }
}
