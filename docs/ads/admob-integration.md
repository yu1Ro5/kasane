# KASANE 0.2.0 の広告配信と運用

概要のスクロール末尾に320 × 50ptのバナーを1枠表示する。0.2.0ではTestFlightをGoogle公式テストID、本番をKASANE本番IDへ分離する。本資料の管理画面の現況は2027年1月1日に本人から確認された情報であり、このPRで管理画面の変更や配信操作は行わない。

## 配信設定

| 環境 | 条件と動作 |
| --- | --- |
| Debug | 既定OFF。Run引数 `--enable-admob-test-banner` を指定した場合だけ公式テストバナー |
| CI・UIテスト・Releaseシミュレーター | OFF。UIテストは `--ui-testing --stub-overview-banner` で通信なしのスタブ |
| TestFlight 0.2.0 | 検証済みStoreKit sandbox、KASANE App ID、承認バージョンの一致で公式テストバナー `ca-app-pub-3940256099942544/2934735716`。診断とバナータップ無効化を維持 |
| App Store 0.2.0 | 検証済みStoreKit production、KASANE App ID、承認バージョンの一致で本番ユニット `ca-app-pub-6618364445291146/3680895441` |
| 未検証・未知環境・ID不一致・バージョン不一致 | OFF。本番でテストIDへ切り替えるフォールバックは設けない |
| UMP失敗・広告許可なし・SDKのstart完了待ち・準備処理の中断 | OFF |

- KASANE App IDは `ca-app-pub-6618364445291146~2260915290`。Google Mobile Ads 13.12.0とUMP 3.1.0をSPMで固定する。SDK更新PR #263は本リリースに含めない。
- [AdConfiguration.swift](../../Sources/Services/AdConfiguration.swift) の両承認バージョンは `"0.2.0"`。この承認はビルドに含まれ、遠隔変更できない。既存0.1.5のバイナリや管理画面テストモードは変更しない。
- `GADDelayAppMeasurementInit` を維持する。UMP更新と必要フォームが成功し、`canRequestAds` が真になってからSDKを初期化する。SDKとアダプタの処理完了時、またはSDKの30秒タイムアウト時に `start()` が戻る。完了後にキャンセルと広告許可を確認し、ロード直前にもUMPを確認する。アダプタの `.notReady` や状態一覧の欠落は診断に使う。広告を取得できたかはバナーのロード結果で確認する。
- 初期化前に `coarseLocationCollectionEnabled = false`、パーソナライズ無効、Publisher first-party ID無効、`maxAdContentRating = .general` を設定する。位置権限による概略位置の自動収集を無効にするが、IP由来の地域推定まで停止するとは断定しない。
- 広告リクエストにWorkout、HealthKit、AI入力、種目、重量、回数、統計、Replay、履歴を渡さない。ATT要求とIDFA取得のアプリ独自処理はないが、これだけでTrackingなしとは判断しない。
- ロード中・失敗時は広告の高さを確保しない。同意変更中はバナーを取り外し、完了後の許可を確認する。TestFlightでロードに失敗したら「診断情報をコピー」で `GMA start returned`、アダプタ名・状態・説明、`Banner error` を確認する。SDKの自由記述は、確認済みの定型文だけを診断へ含める。

[SDK導入](https://developers.google.com/admob/ios/quick-start) · [公式テスト広告](https://developers.google.com/admob/ios/test-ads) · [UMP](https://developers.google.com/admob/ios/privacy) · [設定API](https://developers.google.com/admob/ios/targeting) · [start API](https://developers.google.com/admob/ios/api/reference/Classes/GADMobileAds) · [アダプタ状態](https://developers.google.com/admob/ios/api/reference/Enums/GADAdapterInitializationState)

## AdMobと配信先の現況

- 日本のみ配信。欧州GDPRフォームは公開済み。対象地域のUMP表示・拒否・再選択は実機で確認する。ATTを起動するIDFAメッセージは使用しない。
- アプリは準備完了、本番ID一致、ポリシー問題なしと本人から確認済み。`app-ads.txt` はドメイン直下に公開済みで、広告リクエストは未検出。公開後に検出・認証状況を確認する。
- バナー自動更新はGoogle最適化でON。本人の方針に従い本番もONとする。初回ロード直前の独自許可確認を、自動更新ごとの確認とみなさない。同意変更でのビュー破棄、バックグラウンド・画面遷移、ロード失敗時の安全性を実機で確認する。
- **0.1.5の管理画面テストモードは維持する。** 0.2.0のTestFlightは専用テストIDのため管理画面テストモードを必要としない。公開時は0.2.0のテストモードOFFを確認する。
- 管理画面の広告評価上限は現況MA。コードはGであり、管理画面もGへ揃えることを推奨する。既存0.1.5に影響する変更は、このPRでは行わない。

[app-ads.txt認証](https://support.google.com/admob/answer/14538460) · [自動更新](https://support.google.com/admob/answer/3245199) · [バージョン単位のテストモード](https://support.google.com/admob/answer/17080939?hl=en)

## Privacy ManifestとApp Store Connect申告

| マニフェスト | 照合する内容 |
| --- | --- |
| KASANE | アプリ自身のUserDefaultsに `CA92.1` を宣言。用途はSchemaVersionMarkerStoreの `lastSuccessfulSchemaVersion`、WorkoutEndReminderPreferencesの `permissionExplanationShown` / `pendingTappedWorkoutID`。自身の収集項目は空、Trackingはfalseで、SDKの宣言を代替しない |
| Google Mobile Ads 13.12.0 | 概略位置、端末ID、広告データ、操作は関連付けあり。クラッシュ、性能、その他診断も宣言。第三者広告・開発者広告・分析の目的は項目ごとに照合。端末IDにTracking宣言あり。Required Reason APIは起動時間、UserDefaults、ディスク容量 |
| UMP 3.1.0 | 概略位置、操作、性能をアプリ機能目的・関連付けなし・Trackingなしと宣言。Required Reason APIはUserDefaults |

SDK付属のManifestは改変しない。上表は固定SDKのローカルManifestとGoogleの開示を照合した内容で、最終署名済みアーカイブのPrivacy Reportの代わりにはならない。Googleの開示は性能データの関連付けなど、Manifestと記述の粒度が異なる。最終成果物と実際の処理を確認し、項目別の目的・関連付け・Trackingを確定する。

**Tracking申告を確定するまで審査提出しない。** ATT未要求、PPT無効、Publisher first-party ID無効だけで「収集なし」「Trackingなし」と申告しない。追跡が必要と判明した場合は収益化を保留し、広告OFFの修正または配信方式の見直しを行う。

[Googleの開示](https://developers.google.com/admob/ios/privacy/data-disclosure) · [Apple App Privacy](https://developer.apple.com/app-store/app-privacy-details/) · [第三者SDK要件](https://developer.apple.com/support/third-party-SDK-requirements/) · [公開ポリシー](../site/privacy/index.html)

## Xcode Cloudの運用

本人と確認した現行の「Upload TestFlight」は、Deployment PreparationがApp Store Connect、Post-Actionsが内部TestFlightであり、現行ワークフローの成果物で審査提出可能。別ワークフローの作成は不要。内部TestFlightへのポストアクションと、内部テスト専用の配信準備を混同しない。

既存 `ci_post_clone.sh` がXcodeGenを実行し、`KASANE` のReleaseをArchiveする。マージ後に本人が対象mainコミット、0.2.0、ビルド番号、署名、配信準備、内部グループを確認する。このPRではXcode Cloudを手動実行しない。

[AppleのXcode Cloudアクション](https://developer.apple.com/documentation/xcode/configuring-your-xcode-cloud-workflow-s-actions)

## リリース前チェックリスト

マージ後、本人が以下を実施して証拠を記録する。実機、最終署名済みアーカイブ、管理画面の確認は、このPRのローカルテストだけでは完了しない。

1. TestFlight 0.2.0とビルド番号を照合し、公式テストIDとテスト広告表示を確認。診断とタップ無効化を確認し、テスト表示を確認できなければ終了する。本番広告を検証目的でロード・クリックしない。
2. UMPの地域別フォーム、拒否、再選択、更新エラーを確認する。低速・オフラインで、UMPが失敗した場合は広告が表示されないことを確認する。UMPが成功してSDKのstartが戻った場合は、その時点のアダプタ状態と後続のバナーロード結果をそれぞれ記録する。接続を戻し、概要を開き直すかアプリを再起動して公式テスト広告の表示を再確認する。startやロードを待つ間、ロード失敗時、同意変更中に不要な空白や残存バナーがないことも確認する。
3. 公式テスト広告で観察できる範囲で、更新中の画面遷移、バックグラウンド復帰、同意変更後の停止を確認。本番ユニット固有のGoogle最適化による更新挙動は未検証として区別する。小型端末、Dark Mode、Dynamic Type、VoiceOver、Workout保存、Replayへの影響を確認する。
4. 「この広告について・報告」、メール報告導線を確認。TestFlightではバナータップを無効にしているため、AdChoicesを開く操作は検証できない。本人が別途許可したDebugの公式テスト広告（`.googleTest`）で、広告別のAdChoices等から利用情報をアプリ内で確認できるか、可能な範囲で検証する。一般的な説明だけでApple 2.5.18を満たしたとは扱わない。テスト広告で確認不能な場合は未確認として収益化を保留する。
5. 最終署名済みReleaseアーカイブの0.2.0、App ID、SDK固定版、全Manifestと署名を確認し、OrganizerのPrivacy Reportを生成。Googleの開示、実処理、ASC収集ラベル、Tracking申告、広告有無、年齢制限申告と照合する。
6. 改訂ポリシーの公開URL、ASCのPolicy URL、アプリ内リンクを照合。広告報告で任意提供される連絡先等もAppleの申告条件で確認。App Review Notesに表示箇所、同意変更、報告、データ用途、配布環境の条件を記載する。
7. **⑦ AdMob配信設定**：本番ID、準備完了、ポリシーセンター、自動更新ON（Google最適化）、広告ソース、評価上限G推奨を確認。既存0.1.5に影響する変更を行わない。
8. **⑧ テストモード**：0.1.5はONを維持。0.2.0の公開時はOFFを確認。TestFlightは公式テストIDで安全に分離する。
9. **⑨ 同意・サイト**：日本のみ配信、公開済み欧州GDPRフォーム、IDFAメッセージ不使用、ドメイン直下のapp-ads.txtと認証・検出状況、ポリシー公開を確認する。
10. **⑩ ASC・配信準備**：Privacy Reportと収集ラベル・Tracking・広告有無・年齢制限申告を確定。現行Upload TestFlightのApp Store Connect準備と内部TestFlightポストアクションを確認。Tracking未確定のまま審査提出しない。

[App Review Guidelines 2.5.18・5.1.3](https://developer.apple.com/app-store/review/guidelines/) · [広告レビューセンター](https://support.google.com/admob/answer/7672109)

## 停止と切り戻し

承認バージョンを両方 `nil` に戻した広告OFF版を配布する。既存バイナリの承認値は遠隔変更できない。既存0.1.5の管理画面設定を変更して切り戻さない。特定広告の問題は本人が広告レビューセンターで確認する。ユニット削除は不可逆であり、このPRでは行わない。公開後の監視や審査提出・リリースも本人が行う。
