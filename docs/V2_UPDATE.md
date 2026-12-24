# OniTan v2.0.0（build 3）変更点とビルド手順

## 変更点

### 準1級の問題を全面刷新（651問）
- 10分野の問題を新しく作り直し（TSV 原稿 → `Scripts/build_jun1_content.py` で JSON を生成）。詳細は `Content/jun1/README.md`。
- 本番に混ざっていた見本データ（`*_questions.json` 10ファイル）を廃止。
- 旧データの誤り（読みの誤り、誤字でない字を誤字とする問題、原文と違う引用など）は `Content/jun1/REVIEW_LOG.md` に記録。
- 「熟語の読み・一字訓」を本来の形式（熟語の中の一字を訓読みする）に変更。
- 書き取りに「意味」のヒントを出すようにし、道場から練習できるようにした（これまで書き取りはどこからも出題されていなかった）。
- 誤字訂正で、問題文の代わりに指示文が表示されていた不具合を解消（データ側の `prompt` を外した）。

### 画面（UI/UX）
今の画面の問題点と直したこと：

| 問題点 | 直したこと |
|---|---|
| ホームに同じ大きさのカードが6枚並び、何から始めればよいか分からない | 「今日の稽古」カードを一番上に大きく置き、10問ボタンを1つにした |
| 今日あと何問かが分からない | 今日の正解数をリングで表示（目標10問）。達成後は「もう10問」に変わる |
| 合格までどれくらいかが見えない（計算の仕組みはあったが未使用だった） | 「合格準備度」カードを追加。いちばん苦手な道場へ直接進めるボタン付き |
| 道場の正答率が一度も表示されていなかった（stageIDs が空のため） | 問題ごとの記録から正答率と習得の進み具合を出すようにした |
| 道場一覧が正答率順に並び替わり、目的の道場を探しにくい | 本番の出題順で固定。ホームにも道場タイル（進み具合バー付き）を並べた |
| 表外の読み・熟語の一字訓・書き取りの道場が無かった | 3つの道場を追加（全10道場） |

### 保存データ
- 問題を入れ替えたため、**ステージのクリア状況とステージ別成績だけ**リセットされます（`stageContentVersion`）。
- XP・レベル・連続日数・お気に入りはそのまま残ります。

### 追加・変更した主なファイル
- `Content/jun1/*.tsv`（問題原稿）、`Scripts/build_jun1_content.py`（生成・検証）
- `OniTan/HomeView.swift`（ホームを作り直し）
- `OniTan/MasteryRepository+Progress.swift`（新規：道場ごとの進み具合）
- `OniTan/CategoryTrainingView.swift`、`TrainingModePickerView.swift`、`ReadinessCalculator.swift`、`MainView.swift`、`QuestionKind.swift`、`Data.swift`、`AppState.swift`、`StudyStatsRepository.swift`、`QuizContentVersion.swift`、`OniComponents.swift`
- `OniTan/Resources/categories.json`（道場を10に）
- `ArtworkPrompts/IMAGE_LIST.md`（画像生成リスト）
- `project.yml`（2.0.0 / build 3）

## Mac でのビルド手順

クラウドでは Xcode を動かせないため、**まだ一度もビルドしていません**。以下を Mac で行ってください。

```sh
cd OniTan                      # リポジトリのフォルダ
git fetch origin
git checkout claude/v2-update
brew install xcodegen          # 入っていなければ
xcodegen generate              # project.yml から OniTan.xcodeproj を作り直す（必須）
python3 Scripts/build_jun1_content.py --check   # 問題データの検証（「合計 626問」と出れば OK）
open OniTan.xcodeproj
```

※ リポジトリにある `OniTan.xcodeproj` は古く（存在しない stage58.json などを参照）、そのままでは開けても正しくビルドできません。必ず `xcodegen generate` を先に。

Xcode で：
1. スキーム `OniTan`、シミュレーター iPhone を選んで ⌘B（ビルド）。
2. ⌘U（テスト）。`AppStateTests` は `stageContentVersion` を使うよう直してあります。
3. ⌘R で起動して、次を確認：
   - ホーム：「今日の稽古」→「10問はじめる」で出題が始まる
   - 道場タイルが10個（表外の読み・熟語の一字訓・書き取りを含む）並び、タップで各道場が開く
   - 誤字訂正の問題で、誤字を含む文が表示される
   - 書き取りの問題で「意味」のヒントが出る
   - 総合模試（ミニ）が最後まで解ける
4. Signing & Capabilities でチーム（DEVELOPMENT_TEAM）を選んでから、Product > Archive。

ビルドでエラーが出たら、エラー文をそのまま貼ってもらえれば直します。

## App Store Connect（本人の作業）
- バージョン 2.0.0 を作成し、build 3 を選ぶ。
- 「このバージョンの最新情報」の案：
  > 準1級の問題を全面的に作り直しました（全10分野・651問）。ホーム画面を新しくし、今日の目標と合格準備度がひと目で分かるようになりました。表外の読み・熟語の一字訓・書き取りの道場を追加しました。
- スクリーンショットは新しいホーム画面に差し替えるのがおすすめ（`ArtworkPrompts/IMAGE_LIST.md` の3）。
- asc-submit で送る場合の記入例：`docs/asc/onitan.yaml`
