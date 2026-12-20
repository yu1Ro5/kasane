# 概要画面のAdMobテストバナー

Issue #235で導入。Issue #236のPhase 1は2026-12-20に公式資料を確認した。

## SDKと配置

- Google Mobile Ads 13.12.0、UMP 3.1.0をSPMで固定する。公式Package.swiftのGMA側UMP制約は1.1.0以上4.0.0未満で、採用版は範囲内。iOS 26、Swift 6、Xcode 27の既存設定を使用する。
- 設定の正本はproject.yml。生成したxcodeprojは登録しない。
- App IDは `Sources/Info.plist` のKASANE専用 `ca-app-pub-6618364445291146~2260915290`。広告ユニットは `LiveAdBannerViewModel.demoAdUnitID` のGoogle公式固定バナー用 `ca-app-pub-3940256099942544/2934735716`。
- 通常のTestFlightでは概要のスクロール末尾に公式テスト広告を1枠置く。Phase 2検証専用ビルドではその下に手動検証欄を追加する。PR #264でUIKitとSwiftUIの広告表示領域をロード前に320 × 50pt確保する形に変更した。SwiftUI側の枠は読み込み中・失敗時も確保され、TestFlightでは未表示時に診断が加わる。
- SDKへ渡すのはテストID、表示サイズ、プライバシー設定、空の広告Requestのみ。Workout、HealthKit、種目名、重量、回数、履歴、Stats、Replayは渡さない。
- 同意フォームのロード後にもタスクのキャンセルを検査する。概要から移動した場合はフォームの提示を中止する。

[導入](https://developers.google.com/admob/ios/quick-start)、
[バナー](https://developers.google.com/admob/ios/banner)、
[サイズAPI](https://developers.google.com/admob/ios/api/reference/Functions)、
[公式テストID](https://developers.google.com/admob/ios/test-ads)、
[GMA Package.swift](https://github.com/googleads/swift-package-manager-google-mobile-ads/blob/13.12.0/Package.swift)、
[UMP Package.swift](https://github.com/googleads/swift-package-manager-google-user-messaging-platform/blob/3.1.0/Package.swift)

## 有効化と同意

Debugは初期設定OFFで、Run引数に `--enable-admob-test-banner` を指定すると有効になる。UIテストはOFFまたはスタブ。Releaseでは署名検証済みのStoreKit sandbox判定で公式テスト広告を有効にする。App Store productionと未検証の配布判定はOFF。

UMP更新、必要なフォームのロード・提示、canRequestAds確認、SDK設定・初期化、バナー取得の順に実行する。更新やフォームでエラーになった場合は、過去の同意が残っていても広告を取得しない。必要な場合は概要末尾に「広告のプライバシー設定」を表示する。再選択開始時に広告を外し、結果を再評価する。

パーソナライズとPublisher first-party IDを初期化前に無効化する。ATTを要求するAPIおよびNSUserTrackingUsageDescriptionは追加しない。年齢適合性の補助として広告コンテンツ評価をgeneralに制限する。IDFAの許可を求めず、SDKへのユーザー識別子やターゲティング情報の設定も行わない。SKAdNetworkによるコンバージョン計測は今回の対象外のため、その一覧は追加しない。

[UMP](https://developers.google.com/admob/ios/privacy)、
[フォームAPI](https://developers.google.com/admob/ios/privacy/api/reference/Classes/UMPConsentForm)、
[パーソナライズ制御](https://developers.google.com/admob/ios/targeting)、
[ATTとfirst-party ID](https://developers.google.com/admob/ios/privacy/strategies)

## プライバシーと配布条件

Googleのデータ開示資料には、診断ログ、性能情報、端末識別子、広告データ、概略位置、操作情報が列挙されている。テスト広告でもこれらが収集されないとは判断しない。非パーソナライズ設定も、SDKの全通信停止を意味しない。

既存のPrivacyInfo.xcprivacyはアプリ自身の収集項目が空でTrackingがfalse。今回アプリ独自の収集は増やさないため維持する。SDKのマニフェストをこのファイルで代替してはいけない。既存ポリシーの「広告SDKを使用していない」という説明は、配布版の挙動と開発用テスト機能を区別する文章に更新する。

配布前に次を完了する。今回の環境では未完了のため、SDKを含むビルドを無条件に配布可能とは判断していない。

1. 実際のアーカイブでGMA・UMPの署名、PrivacyInfo.xcprivacy、Required Reason API、Xcode Privacy Reportを検査する。
2. App Store Connectで端末ID、概略位置、広告データ・操作、クラッシュ・性能情報の各項目について、実際の収集、第三者広告・分析等の目的、ユーザーとの関連付け、Trackingを確認して申告する。「データ収集なし」の継続は自動的に判断しない。
3. Releaseの通信確認を行い、初期化前のSDK動作も含めて申告と公開ポリシーを照合する。
4. AdMob側でKASANEの地域別メッセージ設定と同意フォームを検証する。UMPで設定エラーが発生した場合は広告取得を止める。
5. 年齢レーティング、健康データ利用禁止、不適切広告の報告手段を確認する。外部ユーザー向けの広告報告導線は#236で用意する。

Googleのマニフェスト対応はGMA 11.2.0以降。Appleは第三者SDKの挙動も開発者の責任として扱い、健康・フィットネスデータの広告利用を制限する。SDKの組み込みだけで審査要件を満たしたとは判断しない。

[Googleデータ開示](https://developers.google.com/admob/ios/privacy/data-disclosure)、
[Apple App Privacy](https://developer.apple.com/app-store/app-privacy-details/)、
[第三者SDK要件](https://developer.apple.com/support/third-party-SDK-requirements/)、
[審査ガイドライン 2.5.18、5.1.3](https://developer.apple.com/app-store/review/guidelines/)

## #235導入時の検証

UIテストの `--ui-testing` は実広告の有効化引数より優先する。さらに `--stub-overview-banner` がある場合だけ決定的なバナーを表示する。通常のScreenshot CIはOFFで、既存の5枚・1テストを維持する。回帰テストに1件を追加し、末尾の広告1枠、Workoutでの非表示、UIテストでの実広告OFFを確認する。

Unit Testは機能フラグ、同意更新失敗時の遮断、同意前のSDK未初期化、再選択後の許可・撤回、初期化の重複防止を確認する。

ローカルのXcodeGen生成、swift-format、plist構文、git diff --checkは成功。AdConfiguration単体のSwift実行でDebugの明示ON、Releaseの強制OFF、UIテスト優先を確認した。Observableを含む同意処理の単体実行は、マクロの子プロセスを起動するsandbox-execがOperation not permittedとなり停止した。Xcode 27でDebugビルドとUnit/UI Testを試行したが、SwiftPMの診断キャッシュへの書き込みがOperation not permittedとなり、依存解決で停止した。CoreSimulatorServiceにも接続できない。SDK配布zipの直接取得もHTTP 403となった。iOSビルド・テスト・実画面・実広告表示の成功は未確認。

再実行手順は次のとおり。

```sh
xcodegen generate --spec project.yml
xcrun simctl list devices available
xcodebuild -project KASANE.xcodeproj -scheme KASANE -configuration Debug \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro' CODE_SIGNING_ALLOWED=NO build
xcodebuild -project KASANE.xcodeproj -scheme KASANE -configuration Debug \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro' CODE_SIGNING_ALLOWED=NO \
  -only-testing:KASANETests \
  -only-testing:KASANEUITests/KASANEUIRegressionTests/testOverviewTestBanner test
```

実機では広告ON/OFF、公式Test Ad表示、機内モード、広告読み込み中の画面移動、再選択・撤回、再起動を確認する。小画面、縦横、Light/Dark、最大Dynamic Type、VoiceOverで末尾までスクロールし、カードとタブバーを覆わないことを確認する。通信観測でOFF・UIテスト・Releaseが広告取得しないことも確認する。

この時点のTestFlight検証は未実施だった。PR #264のマージ後は、Google公式サンプルApp IDと固定サイズの公式テストバナーで実機表示を確認したとの報告がある。

## TestFlightでのテスト広告表示（2026-11-11追記）

Release配布ではStoreKit 2の署名済み `AppTransaction.shared` を用い、`environment == .sandbox` で検証成功した場合にだけGoogle公式デモバナー（`googleTest`）を有効にする。`production`、検証失敗、取得エラーではOFFのままとする。コンパイル設定の `DEBUG` だけでTestFlightを判別しない。Debugの明示的有効化、UIテスト時の広告OFF／スタブは維持する。

本変更は**TestFlightで表示を試すための機能フラグ変更**であり、プライバシー確認・App Store Connectの申告・同意設定・実機確認の完了を意味しない。TestFlightに配布する前に「プライバシーと配布条件」のゲートを満たす必要がある。Google公式デモApp IDでUMP同意情報の更新が失敗した場合は、既存の安全な動作どおり広告を出さない。同意を省略して表示を強制しない。

TestFlight実機では、概要画面末尾のテストバナー表示／同意とプライバシー設定／通信失敗時の非表示を確認する。同じコードのApp Store本番配布では広告が無効であることを確認する。本番広告IDへの切り替えと収益化はIssue #236で別途扱う。

参考： [Apple AppTransaction](https://developer.apple.com/documentation/storekit/apptransaction)、[Apple StoreKit sandbox](https://developer.apple.com/documentation/storekit/testing-in-app-purchases-with-sandbox)、[Googleテスト広告](https://developers.google.com/admob/ios/test-ads)。

## TestFlight失敗時の画面内診断（2026-11-11）

- TestFlightに限り、概要の広告枠で広告未表示時に高さ140pt以上の診断カードを表示する。StoreKitの配布判定、UMP進行段階、`canRequestAds`、SDK初期化状態、バナー読み込みエラーのNSErrorドメイン／コード／説明を出す。カードの「診断情報をコピー」からテキストをコピーできる。
- 正常に広告が読み込めた場合は診断カードを消してテスト広告を表示する。TestFlightの広告読み込み失敗時も高さ0に折りたたまずエラーを表示する。
- 署名済みAppTransactionでsandboxが確認できた時のみ広告を取得する。未検証のsandbox判定やStoreKit取得失敗時は診断表示のみ。App Store production / 通常のDebug OFF / UIテストに診断カードは表示しない。StoreKit取得失敗時のsandboxReceipt判定は診断表示専用で、広告有効化には使用しない。
- UIテストのスタブと通常のスクリーンショットは維持する。広告テストID、既存のUMP同意フローと本番広告OFFは変更しない。
- 本変更自体は本番公開可否・プライバシー申告・Google UMP設定を解決しない。診断値は個人情報（Workout履歴など）を含めないが、SDKエラーテキストを共有する場合は内容を確認する。
- 実機TestFlightで、広告成功・UMPエラー・バナーエラー・オフラインの状態とレイアウトを検証する。CIではTestFlightの署名と実ネットワークは再現できない。

## Phase 1のTestFlight確認

2026-12-20のローカル検証では、iPhone 18 Pro（iOS 27.2シミュレーター）の概要末尾に、KASANE専用App IDで取得した公式バナーと「Test mode」ラベルが表示された。KASANE専用アプリIDを使ったTestFlight実機での表示は、ビルド321で確認したとテスターから報告を受けた。

1. 配布条件を確認したうえで、署名済みのReleaseアーカイブをXcode Organizerから「TestFlight Internal Only」でアップロードする。ビルド番号はXcodeで管理するか、未使用の番号で再アーカイブする。TestFlightの内部テスターに割り当て、iPhoneで対象ビルド番号を確認する。[Appleの配布手順](https://developer.apple.com/documentation/xcode/distributing-your-app-for-beta-testing-and-releases/)
2. #264で表示を確認したときと同じ端末・ネットワーク・280blocker・iCloudプライベートリレーの状態で起動する。概要末尾で「Googleのテスト広告」と320 × 50ptのバナーを確認する。本番比較の読み込みボタンは無効。専用アプリIDと比較の無効化がPhase 1の差分で、公式バナーの描画、SDK、UMP、診断は#264の実装を使用する。
3. 未表示の場合は「診断情報をコピー」から、ビルド番号、StoreKit判定、UMP、SDK・アダプター状態、アプリID、広告ユニット、サイズ、エラードメイン・コード・Response IDを記録する。次の試行ではネットワーク条件を一項目ずつ変え、結果を記録する。診断がロード前で止まった場合は、その時点までの項目を残す。
4. オフラインでの再起動、必要な地域での同意フォームとプライバシー設定、設定変更後の広告の扱いを確認する。概要のスクロール、Workoutの入力・保存、Replayが使えることも確認する。
5. 専用アプリIDで失敗が再現した場合は、比較の無効化を維持して `GADApplicationIdentifier` を #264 の `ca-app-pub-3940256099942544~1458002511` に戻した比較ビルドを使う。配布を止める場合はTestFlightから該当ビルドを期限切れにする。#264で複数変更が重なったため、以前の失敗原因は実機の比較結果が出るまで未確定。

## Phase 2 本番広告ユニットのテスト

KASANE専用アプリID `ca-app-pub-6618364445291146~2260915290` と本番バナー広告ユニット `ca-app-pub-6618364445291146/3680895441` を使用する。公式固定サイズテストユニット `ca-app-pub-3940256099942544/2934735716` を比較用に維持する。SDKは Google Mobile Ads 13.12.0 と UMP 3.1.0、バナーは320 × 50pt。

### テストモード方式

| 方式 | 動作と制約 |
| --- | --- |
| A. AdMobのテストアプリ | アプリとマーケティングバージョンを指定し、対象バージョンへのAdMob広告をテストモードで配信する。端末IDやATT許可は不要。設定がオフになった場合や対象バージョンを間違えた場合はこの保護が働かない。 |
| B. GMA SDKのテスト端末設定 | 対象iPhoneでGoogle Mobile Ads SDK自身がログに出す識別子を `testDeviceIdentifiers` に設定する。AdMob管理画面にIDFAを登録する方式は、ATT拒否・未要求時にマッチしない。SDKプロパティの読み戻しで確認できるのは設定値まで。 |
| C. 両方を使用（採用） | Aを主とし、Bを追加する。管理画面の設定と端末識別子の両方を確認してから、専用ビルドで一度ずつ手動ロードする。 |

[Googleのテストアプリ設定](https://support.google.com/admob/answer/17080939)、
[テスト方式の比較](https://support.google.com/admob/answer/9388275)、
[管理画面のテスト端末とATT](https://support.google.com/admob/answer/9691433)、
[iOS SDKのテスト広告](https://developers.google.com/admob/ios/test-ads)、
[SDKのリクエスト設定](https://developers.google.com/admob/ios/api/reference/Classes/GADRequestConfiguration)

公開SDKでは管理画面のアプリ単位テストモード、端末識別子のマッチ、受信した広告のテストモードを確実に確認するAPIを確認できなかった。診断はSDKへの設定と、テスターが管理画面で確認した事項や目視したラベルを個別に記録する。SDKが未初期化、UMPが失敗またはリクエスト不可、StoreKitが未検証の場合は本番広告ユニットを使わない。App Store配布は広告OFF。Debug・シミュレーター・通常Releaseには検証用のコンパイル条件が成立せず、CI・UIテストでも本番広告ユニットを使えない。[AppleのStoreKit配布環境](https://developer.apple.com/documentation/storekit/apptransaction/environment)、[AppleのTestFlightとsandbox](https://developer.apple.com/documentation/storekit/testing-in-app-purchases-with-sandbox)

### 管理画面と配布の準備

1. AdMobの「設定 → テストアプリ」で、KASANEのマーケティングバージョン `0.1.5` を登録して Test mode をオンにする。公開中の `0.1.4` は対象に含めない。将来 App Store 向けに `0.1.5` を使う場合は、検証を終了し、後述の停止・切り戻し手順に従って AdMob 側の設定を整理してから公開する。[Appleのマーケティングバージョン](https://developer.apple.com/documentation/bundleresources/information-property-list/cfbundleshortversionstring)
2. AdMobの「アプリ → KASANE → 広告ユニット → 対象バナー → 詳細設定」で「自動更新」を無効にする。対象ユニットはAdMob Networkのみで検証し、第三者メディエーションが有効ならロードを見送る。[自動更新の設定](https://support.google.com/admob/answer/3245199)、[iOSバナーの更新](https://developers.google.com/admob/ios/banner)

### Xcode Cloudによる内部TestFlight配信

PRのマージ前に、App Store Connectの「KASANE → Xcode Cloud → Workflows」で既存の内部TestFlight配信用ワークフローを編集する。

1. Start ConditionsのBranch Changesで、`main` へのマージを含むブランチ更新が対象になっていることを確認する。
2. ActionsのArchiveで、プラットフォームをiOS、スキームを `KASANE` に設定する。Deployment Preparationは **TestFlight (Internal Testing Only)** を選ぶ。この設定で作成されたビルドはApp Store公開に使用できない。[AppleのArchiveアクションの設定](https://developer.apple.com/documentation/Xcode/Configuring-Your-Xcode-Cloud-Workflow-s-Actions)
3. Post-ActionsのTestFlight Internal Testingで、検証担当者だけの内部グループを指定する。[内部テスターの追加](https://developer.apple.com/help/app-store-connect/test-a-beta-version/add-internal-testers)
4. Environmentに `KASANE_ADMOB_VERIFICATION=1` を追加して保存する。この変数は手順2の内部配信用ワークフローにだけ設定する。[Appleのワークフロー設定](https://developer.apple.com/documentation/Xcode/Xcode-Cloud-Workflow-Reference)
5. マージ後、Xcode Cloudのログで `Generating KASANE.xcodeproj (project-admob-verification.yml)` とArchiveの成功を確認する。TestFlightではバージョン `0.1.5`、Xcode Cloudのビルド番号、内部グループを照合する。検証版と通常版は同じバージョン番号なので、インストール前にビルド番号まで確認する。

`ci_scripts/ci_post_clone.sh` は、上記の変数を設定した Xcode Cloud の `main`・`KASANE`・Archive アクションに限り、検証用のXcodeGen定義を使う。通常のプロジェクト生成と、変数を設定していない配信用ワークフローでは、`KASANE` のArchiveに `Release` を使う。将来のApp Store用ワークフローは `KASANE_ADMOB_VERIFICATION` を設定せず、`Release` でアーカイブする。GitHub Actionsは引き続き品質確認を担当する。

### iPhoneでの検証

1. Phase 1の実機表示を確認済みであることを確認する。Macのコンソールで接続した同じiPhoneのKASANEを監視し、Google Mobile Ads SDKが公式テスト広告の初回リクエストで出す `testDeviceIdentifiers` の値を控える。専用版でログを取得できない場合は、同じiPhoneで公式ユニットだけを使う通常のTestFlight版、またはこのリポジトリのDebug版を `--enable-admob-test-banner` で起動して確認する。ログが取れない場合は作業を止める。IDFA、UMPのデバッグ識別子、他端末の値は使わない。
2. TestFlightで専用バージョンと対象ビルド番号を確認してインストールする。概要末尾で公式テスト広告の状態と「本番広告ユニットのテスト」を確認する。端末識別子を入力し、AdMobの対象バージョンの Test mode と対象ユニットの自動更新設定を再確認してチェックを入れる。識別子はアプリ内で永続化せず、診断やGitにも含めない。
3. 「テスト広告を読み込む」を1回押す。成功時は広告上部の「Test mode」を目視し、ラベル確認ボタンを押して「診断情報をコピー」で記録する。ラベルがない場合は広告をタップせず、直ちに「検証を停止」を押す。広告のタップ操作は実装でも無効にしている。第三者の広告にはラベルが出ない場合があるため、ラベルなしの表示を成功として扱わない。
4. 失敗時も診断をコピーする。原因の確認後に手動で再試行できる。診断にはバージョン・ビルド、StoreKit、許可条件、SDK設定の有無、UMP、SDK初期化・アダプター、リクエスト時刻、レスポンス、エラーコード、Response ID、所要時間、表示サイズが含まれる。ロード前やレスポンスがない失敗では取得できない項目がある。
5. 幅変更、他画面への遷移、バックグラウンド復帰、通信復帰、プライバシー設定の再提示で本番ユニットが自動ロードされないことを確認する。プライバシー設定を開いた時点で検証バナーは破棄される。停止後もバナーが消え、同じ概要画面のセッションでは再ロードできないことを確認する。概要、Workoutの入力・保存、Replay、Dynamic Type、Dark Modeも確認する。画面確認用に、ロード前と成功時または失敗時の診断のスクリーンショットを記録する。

### ローカルで確認した表示

iPhone 18 Pro（iOS 27.2シミュレーター）のDebugビルドで、Google公式固定サイズバナーと「Test mode」を概要末尾に確認した。本番広告ユニットの実リクエストと検証専用パネルの実機表示は、署名済みの内部TestFlight版で確認する。

### 停止、切り戻し、残存リスク

「検証を停止」でアプリがバナーを破棄する。遷移・バックグラウンド復帰・通信復帰で、使い終えたロード操作は再実行されない。発行済みのリクエストの取り消しは保証できない。SDKに設定した端末識別子はアプリのプロセス終了まで維持される。

検証を終了する場合は、Xcode Cloudの内部配信用ワークフローから `KASANE_ADMOB_VERIFICATION` を削除し、以降の自動配信を `Release` に戻す。各端末で停止してアプリを終了し、専用ビルドをアンインストールする。TestFlightで専用ビルドを期限切れにし、必要に応じて通常ReleaseのTestFlight版に戻す。旧検証ビルドからリクエストされる可能性がある間は、AdMobのテストモードと自動更新OFFを維持する。テストアプリを解除すると対象バージョンにライブ配信され得るため、運用側で旧ビルドが使われなくなったことを確認してから解除する。TestFlightの期限切れ操作だけで進行中の通信が即時停止したとは判断しない。

### Phase 3に残す作業

- App Store向けの明示的な有効化と停止・切り戻し手段、SDK初期化失敗時の取り扱いを設計する。
- 地域別同意、プライバシーポリシー、App Privacy、実アーカイブのSDKマニフェストと通信、広告の識別・報告手段・年齢適合性を照合する。
- AdMobとストアの紐付け、app-ads.txt、アプリと広告ユニットの審査、実機レイアウトとロード失敗時の動作を確認する。

[Apple App Privacy](https://developer.apple.com/app-store/app-privacy-details/)、
[App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/)、
[AdMobのアプリ確認](https://support.google.com/admob/answer/14538460)
