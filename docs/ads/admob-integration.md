# 概要画面のAdMobテストバナー

Issue #235で導入。Issue #236のPhase 1は2026-12-20に公式資料を確認した。

## SDKと配置

- Google Mobile Ads 13.12.0、UMP 3.1.0をSPMで固定する。公式Package.swiftのGMA側UMP制約は1.1.0以上4.0.0未満で、採用版は範囲内。iOS 26、Swift 6、Xcode 27の既存設定を使用する。
- 設定の正本はproject.yml。生成したxcodeprojは登録しない。
- App IDは `Sources/Info.plist` のKASANE専用 `ca-app-pub-6618364445291146~2260915290`。広告ユニットは `LiveAdBannerViewModel.demoAdUnitID` のGoogle公式固定バナー用 `ca-app-pub-3940256099942544/2934735716`。
- OverviewViewのスクロール末尾に1枠を置く。PR #264でUIKitとSwiftUIの広告表示領域をロード前に320 × 50pt確保する形に変更した。SwiftUI側の枠は読み込み中・失敗時も確保され、TestFlightでは未表示時に診断が加わる。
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

2026-12-20のローカル検証では、iPhone 18 Pro（iOS 27.2シミュレーター）の概要末尾に、KASANE専用App IDで取得した公式バナーと「Test mode」ラベルが表示された。TestFlight実機での表示は未確認。

1. 配布条件を確認したうえで、署名済みのReleaseアーカイブをXcode Organizerから「TestFlight Internal Only」でアップロードする。ビルド番号はXcodeで管理するか、未使用の番号で再アーカイブする。TestFlightの内部テスターに割り当て、iPhoneで対象ビルド番号を確認する。[Appleの配布手順](https://developer.apple.com/documentation/xcode/distributing-your-app-for-beta-testing-and-releases/)
2. #264で表示を確認したときと同じ端末・ネットワーク・280blocker・iCloudプライベートリレーの状態で起動する。概要末尾で「Googleのテスト広告」と320 × 50ptのバナーを確認する。本番比較の読み込みボタンは無効。専用アプリIDと比較の無効化がPhase 1の差分で、公式バナーの描画、SDK、UMP、診断は#264の実装を使用する。
3. 未表示の場合は「診断情報をコピー」から、ビルド番号、StoreKit判定、UMP、SDK・アダプター状態、アプリID、広告ユニット、サイズ、エラードメイン・コード・Response IDを記録する。次の試行ではネットワーク条件を一項目ずつ変え、結果を記録する。診断がロード前で止まった場合は、その時点までの項目を残す。
4. オフラインでの再起動、必要な地域での同意フォームとプライバシー設定、設定変更後の広告の扱いを確認する。概要のスクロール、Workoutの入力・保存、Replayが使えることも確認する。
5. 専用アプリIDで失敗が再現した場合は、比較の無効化を維持して `GADApplicationIdentifier` を #264 の `ca-app-pub-3940256099942544~1458002511` に戻した比較ビルドを使う。配布を止める場合はTestFlightから該当ビルドを期限切れにする。#264で複数変更が重なったため、以前の失敗原因は実機の比較結果が出るまで未確定。

## 本番広告ユニットを使う前の条件

- Phase 1の実機確認が完了したら、AdMobの「設定 → テストアプリ」でKASANEの検証専用バージョンを登録し、テストモードをオンにする。公開版と異なるマーケティングバージョンを用意する。Googleの手順はアプリバージョンを指定するため、ビルド番号だけでの隔離に依存しない。対象版がリクエストできる間はテストモードを維持する。テストアプリを削除するとライブ配信が始まり得る。[Googleのテストアプリ設定](https://support.google.com/admob/answer/17080939)
- Googleの公開SDK資料からは、管理画面のテストモードをリクエスト前に確実に検証するAPIを確認できない。パブリッシャー一致も課金防止には使えない。Phase 2では専用ビルドでのみ比較を有効にし、管理画面で対象バージョンの設定を確認したあとに手動ロードする構成を検討する。同意・幅変更での自動再ロードも遮断する。設定を確認できない間は公式テスト広告を使う。
- IDFAを登録した実機の認識には、iOS 14.5以降で対象アプリのATT許可が必要とGoogleは説明している。KASANEはATTを要求しない。SDKで端末を限定する場合は、公式デモ広告のリクエストでSDKがログに出すテスト端末識別子を、検証専用ビルドの `MobileAds.shared.requestConfiguration.testDeviceIdentifiers` に最初のリクエストより前に設定する。識別子はリポジトリにも配布版にも含めない。[AdMob管理画面のテスト端末](https://support.google.com/admob/answer/9691433)、[iOS SDKのテスト広告](https://developers.google.com/admob/ios/test-ads)
- App Store向けは、検証済みproductionの配布判定と明示的なリリース設定の両方を満たす場合だけ、本番ユニットを使用する設計とする。CI・UIテスト優先、同意／初期化失敗時OFFを条件にする。比較用の入力やテスト端末設定は配布モードに持ち込まない。
- 現行コードはSDK初期化のコールバック完了を記録し、アダプター状態を診断に出す。アダプターの準備状態はリクエストの判定に使っていない。本番配信前に初期化失敗時の遮断と、ロード失敗時に空の枠を折りたたむ挙動を検証する。
- 公開前に、プライバシーポリシー・App Privacy・実アーカイブのSDKマニフェストと通信、地域別同意、広告の識別・報告手段・年齢適合性、AdMobのストア紐付け・app-ads.txt・審査、実機の成功・失敗時のレイアウトを確認する。[Apple App Privacy](https://developer.apple.com/app-store/app-privacy-details/)、[App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/)、[AdMobのアプリ確認](https://support.google.com/admob/answer/14538460)
- 本番配信の停止手順は解禁前に決める。アプリ内で即時にリクエストを止める仕組みを用意できない場合は、OFFに戻した修正版を配布する。AdMobの広告ユニット削除はそのユニットからの配信を停止するが、復元できず、インストール済みアプリのリクエスト処理も残る。[Googleの広告ユニット削除手順](https://support.google.com/admob/answer/3125713)
