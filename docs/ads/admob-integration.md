# KASANE 0.1.5 の広告配信と運用

#235で導入した公式テストバナーを基に、#236では概要のスクロール末尾に320 × 50ptのバナーを1枠表示する。公式テスト広告のTestFlight実機表示はビルド321で確認済み（#265、#266）。以下の配布設定と外部サービスの準備状況は、今回のPRでは未確認。

## 配信設定

| 環境 | 条件と動作 |
| --- | --- |
| Debug | 既定OFF。Run引数 `--enable-admob-test-banner` を指定した場合、Google公式固定バナー `ca-app-pub-3940256099942544/2934735716` を使用 |
| CI・UIテスト・Releaseシミュレーター | OFF。UIテストは `--ui-testing --stub-overview-banner` で通信なしのスタブ |
| TestFlight | 検証済みのStoreKit sandbox、KASANE専用App ID、承認済みバージョンの一致を条件に本番ユニットを使用。該当バージョンのAdMobテストモードが必須 |
| App Store | 検証済みのStoreKit production、KASANE専用App ID、承認済みバージョンの一致を条件に本番ユニットを使用 |
| 検証不能・未知の配布環境、UMP失敗・広告許可なし、SDK初期化待ち | OFF |

- KASANE専用App IDは `ca-app-pub-6618364445291146~2260915290`。本番ユニットは `ca-app-pub-6618364445291146/3680895441`。Google Mobile Ads 13.12.0とUMP 3.1.0をSPMで固定する。
- [AdConfiguration.swift](../../Sources/Services/AdConfiguration.swift) の `testFlightApprovedVersion` と `appStoreApprovedVersion` は既定で `nil`。各段階の条件を確認した後、対応する値に `"0.1.5"` を設定する変更をレビューする。AdMobの管理画面をSDKから照合できないため、TestFlight側の設定値は運用担当者による確認を表す。設定はビルドに含まれる。
- 既存のGADDelayAppMeasurementInitを維持する。地域別UMPの更新と必要なフォームが成功し、`canRequestAds` が真になってからSDKを初期化する。初期化コールバックの後、広告ロード直前にもUMPを確認する。概要末尾の「広告のプライバシー設定」で選択を開き直す間はバナーを外す。
- 広告リクエストにWorkout、HealthKit、種目、重量、回数、統計、Replay、履歴を渡さない。パーソナライズとPublisher first-party IDを初期化前に無効にし、広告コンテンツ評価の上限を `general` にする。ATTは要求しない。SDKがIDFA以外の情報を処理する可能性は残る。
- 広告の表示中は「広告」と「この広告について・報告」を表示する。ロード中と失敗時は広告の高さを確保しない。TestFlightのロード失敗時は診断を表示し、コピーできる。TestFlightではバナーのタップを無効にする。

公式資料（2026-12-21確認）
[Google SDK導入](https://developers.google.com/admob/ios/quick-start) · [固定バナー](https://developers.google.com/admob/ios/banner) · [テスト広告](https://developers.google.com/admob/ios/test-ads) · [UMP](https://developers.google.com/admob/ios/privacy) · [ターゲティング制御](https://developers.google.com/admob/ios/targeting) · [ATTとPublisher first-party ID](https://developers.google.com/admob/ios/privacy/strategies) · [Apple AppTransaction](https://developer.apple.com/documentation/storekit/apptransaction/environment)

## AdMob の準備

1. 「アプリ → KASANE → アプリの設定」で公開中のKASANEのApp Store掲載情報と紐付ける。アプリIDとバナーユニットIDを照合する。
2. 「プライバシーとメッセージ」で、対象地域向けの同意メッセージ（EEA・英国・スイス、対象となる米国州など）を設定して公開する。配信先の地域、言語、ベンダー、選択肢を確認し、ATTを起動するIDFAメッセージは使用しない。表示、拒否、再選択を実機で検証する。
3. App Store ConnectのマーケティングURLを、管理できる開発者サイトに設定する。AdMobが表示する認定販売者行をサイトのルート `/app-ads.txt` に公開し、AdMobの `app-ads.txt` 画面で検出と認証を確認する。GitHub Pagesの場合も、AdMobがクロールするURLでファイルを取得できることを確認する。
4. アプリ審査の完了を待ち、AdMobの準備状況が「準備完了」であることとポリシーセンターに未解決の配信制限がないことを確認する。広告ブロック設定もアプリの年齢レーティングに合わせる。
5. 内部検証前に「設定 → テストアプリ → テストアプリを追加」でKASANEの **0.1.5** のみを指定し、Test modeをオンにする。公開中の0.1.4は含めない。対象バナーはAdMob Networkのみで運用し、「自動更新」を無効にする。これらを確認してからTestFlightの承認バージョンを設定する。

[アプリ審査](https://support.google.com/admob/answer/12206349) · [app-ads.txt認証](https://support.google.com/admob/answer/14538460) · [バナー自動更新](https://support.google.com/admob/answer/3245199) · [アプリ単位テストモード](https://support.google.com/admob/answer/17080939?hl=en)

## App Store Connect の申告と審査

1. 「KASANE → App Privacy」で、最終の署名済みReleaseアーカイブからXcode OrganizerのPrivacy Reportを生成し、SDKマニフェスト、Googleの開示、実機での通信と照合する。[Apple App Privacy](https://developer.apple.com/app-store/app-privacy-details/) · [第三者SDK要件](https://developer.apple.com/support/third-party-SDK-requirements/) · [Googleの開示](https://developers.google.com/admob/ios/privacy/data-disclosure)
2. 次の項目を申告候補とし、データごとに収集の有無、利用目的、ユーザーとの関連付け、Trackingを確定する。「収集なし」で先に提出しない。連絡先など、広告報告でユーザーが開発者に直接提供するデータも、申告要否をAppleの条件で確認する。
3. 更新した[プライバシーポリシー](../site/privacy/index.html)を公開し、App Store ConnectのPrivacy Policy URLとアプリ内の「設定 → プライバシーポリシー」から開けることを確認する。年齢レーティングの回答も確認する。
4. App Review Notesに、表示箇所、UMPの再選択、報告手段、年齢制限と非パーソナライズ、トレーニングデータの扱い、配布環境による表示の条件を書く。Apple 2.5.18の広告ごとのターゲティング情報について、実広告のAdChoices等で、使用した情報をアプリを離れずに確認できるか検証する。アプリ内の説明はKASANEの広告方針を案内する。SDKの表示によって要件を満たせない広告が配信される場合は収益化を保留する。報告受信後は、必要に応じてAdMobの広告レビューセンターで該当広告をブロックし、Googleへ報告する。[App Review Guidelines 2.5.18・5.1.3](https://developer.apple.com/app-store/review/guidelines/) · [AdMob広告レビューセンター](https://support.google.com/admob/answer/7672109)

| マニフェスト | 最終アーカイブで照合する内容 |
| --- | --- |
| KASANE | `Sources/PrivacyInfo.xcprivacy` はアプリ自身の収集項目が空、Trackingはfalse。SDKの宣言はそれぞれのバンドルに含まれる |
| Google Mobile Ads 13.12.0 | 概略位置、端末ID、広告データ、操作を関連付けありと宣言。クラッシュ、性能、その他の診断も宣言。第三者広告、開発者広告、分析の目的は項目別に確認する。端末IDにTrackingの宣言がある。ATT未要求、PPT無効化設定、Publisher first-party ID無効化だけで実際のTracking有無を確定しない。Required Reason APIは起動時間、UserDefaults、ディスク容量 |
| UMP 3.1.0 | 概略位置、操作、性能データをアプリ機能目的・関連付けなし・Trackingなしと宣言。Required Reason APIはUserDefaults |

署名とマニフェストの要件、初期化前を含む端末上の挙動、SDK設定、実際のTrackingの有無を照合する。追跡が必要と判明した場合は広告をOFFのままにし、設定または配信方式を見直す。

## Xcode Cloud による内部TestFlight配信

- 「App Store Connect → KASANE → Xcode Cloud → Workflows」で既存ワークフローを開き、Branch Changesは `main`、ArchiveはiOSの `KASANE`、Deployment Preparationは **TestFlight (Internal Testing Only)**、Post-Actionsは対象の内部テスターグループを確認する。
- 従来の `ci_post_clone.sh` がXcodeGenを実行し、`KASANE` スキームで通常の `Release` をArchiveする。広告用の環境変数は不要。マージ後にArchive構成とビルド番号、内部グループへの配信を照合する。
- 内部限定のビルドはApp Store提出に使えない。公開時は既存ワークフローを維持し、別のApp Store用ワークフローまたはApp Store Connect配布のArchiveで、公開条件を満たしたReleaseを用意する。

[Xcode Cloudのアクション](https://developer.apple.com/documentation/xcode/configuring-your-xcode-cloud-workflow-s-actions) · [内部テスター](https://developer.apple.com/help/app-store-connect/test-a-beta-version/add-internal-testers/) · [Appleの配布手順](https://developer.apple.com/documentation/xcode/distributing-your-app-for-beta-testing-and-releases/)

## TestFlightの最終確認と公開への移行

1. AdMobの0.1.5テストモードと対象ユニットを確認し、内部TestFlightの0.1.5とビルド番号を照合する。概要末尾で1枠と「Test mode」ラベルを確認する。ラベルがなければ広告をタップせず、アプリを終了して検証を止める。
2. UMPの地域別フォーム、再選択、更新エラーとオフラインを確認する。失敗時は診断をコピーし、ビルド、地域、接続条件と合わせて記録する。小型端末、回転、Dark Mode、Dynamic Type、画面遷移、Workout保存、Replay、報告導線を確認する。
3. テスト終了後、TestFlightの承認バージョンを `nil` に戻す。該当する旧ビルドの配信を止め、TestFlightで期限切れにし、テスターにアプリの終了と該当ビルドの削除または広告OFF版への更新を依頼する。期限切れだけで通信の即時停止を判断しない。
4. **0.1.5のテストモードは同じバージョンのApp Store版にも適用される。** 旧TestFlightビルドが使用されていないことを確認してからテストモードを解除する。停止を確認できなければ、解除と0.1.5の収益化を見送る。新しいマーケティングバージョンを使う場合はAdMob設定と承認バージョンを照合し直す。
5. AdMobの準備完了、プライバシー申告、審査要件、実機検証を確認後、App Store側の承認バージョンだけを設定したReleaseを審査に提出する。App Store版にテストモード表示や診断パネルがないことを確認する。公開後はAdMobのレポートとポリシーセンターでリクエスト、表示、配信制限を監視する。自分の広告をクリックしたり、繰り返しリクエストしたりしない。

## 停止と切り戻し

- 特定の広告が問題なら広告レビューセンターで該当広告をブロックする。配信全体を止める必要がある場合、AdMobで対象バナー広告ユニットを削除すると、そのユニットの配信が無効になる。削除は取り消せず、再開には新しいユニットとアプリ更新が必要。表示済み広告や送信済みリクエストを即座に取り消せる保証はない。
- クライアントの広告リクエストも止めるには承認バージョンを両方 `nil` に戻し、広告OFFの修正版を配布する。既にインストールされたバイナリのフラグは遠隔変更できない。旧TestFlightビルドの停止は上記手順で進める。公開版の切り戻しはOFFの修正版を申請して行う。

[AdMobの広告ユニット削除](https://support.google.com/admob/answer/3125713)
