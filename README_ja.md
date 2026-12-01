# Mac Legacy Inspector (MLI)

[English README is available here (README.md)](./README.md)

Apple Silicon Mac に残っている古い Intel 専用アプリ、常駐設定（LaunchAgents / LaunchDaemons）、KEXT、`/usr/local` ツール、残骸ファイルを、**完全ネイティブ Swift（Python / Homebrew / Xcode CLT 依存ゼロ）** で高速に棚卸し・仕分けする macOS ユーティリティです。

---

## 主な特徴

- **完全ネイティブ Swift スキャナー**: Mach-O / FAT ヘッダを直接解析（arm64 / x86_64 / i386 / PPC）。外部ランタイム不要で、まっさらな macOS でもそのまま動作します。
- **macOS システムレポートとの突合比較**: `system_profiler SPApplicationsDataType` と自動比較し、「合計」「両方で一致」「MLIのみ」「システムレポートのみ」を一覧で可視化します。
- **8カテゴリの横断スキャン**:
  - アプリケーション（`/Applications`, `~/Applications`）
  - 常駐設定（`LaunchDaemons` / `LaunchAgents` — 起動先ファイル欠損の亡霊 plist も検出）
  - `/usr/local`（Intel Homebrew のシンボリックリンク・旧ツール・独自ディレクトリ）
  - カーネル拡張（`KEXT`）・システム拡張（`SystemExtensions`）
  - `PrivilegedHelperTools`、`Internet Plug-Ins`、`環境設定パネル`
  - `Application Support` の孤立残骸（3年以上未更新＆対応アプリ未導入）
  - Apple 純正以外のパッケージ履歴（`pkgutil`）
- **1クリック3状態仕分け（未設定 → 削除 → 残す）**:
  - 各行右端のボタンで即切替、`全選択(削除)`（「残す」は自動保護）・`全解除` に対応。
  - 仕分け結果とメモは `~/Library/Application Support/Mac Legacy Inspector/decisions.json` に自動保存。
  - **「AIに相談コピー」** ボタンで、正体不明のファイル情報を1クリックで AI 質問文としてコピー可能。
- **安全な一括ゴミ箱移動スクリプト（`.txt`）書き出し**:
  - `v1.x` はアプリ本体から直接ファイルを削除しません。
  - 現在のスキャン結果のうち「削除」を付けた項目だけを **先頭1行の安全ロック付きシェルスクリプト（`.txt`）** として書き出せます。
  - 実行すると元の所有者・権限を保持したまま **`~/.Trash/MLI_Trash_日時/`** へ移動し、元パス・元権限の対応表（`manifest.txt`）を記録します（元に戻す場合は `manifest.txt` を参照して `sudo mv` で手動復元。`~/.Trash` 書き込みにはターミナルの「フルディスクアクセス」が必要な場合があります）。
- **日英バイリンガル対応**: macOS のシステム言語を自動判定し、トップ画面およびメニューバー `Language` からリアルタイム切替可能。
- **スキャン安全装置**: 経過秒数表示、30秒/90秒の継続メッセージ、中止ボタン、300秒全体タイムアウト、Application Support 配下への `scan.log` 自動記録、ウィンドウ終了時の未書き出し確認ダイアログを搭載。

---

## 動作環境

- **Apple Silicon Mac**（M1 / M2 / M3 / M4 以降）
- **macOS 14.0 (Sonoma) 以降**
- スキャンに管理者権限（`sudo`）は不要です（書き出したゴミ箱移動スクリプトを `/Applications` や `/Library` に対して実行するときのみ `sudo` が必要になります）。

---

## インストール方法

1. リリースページから `Mac-Legacy-Inspector-v1.6.2.dmg`（または `.zip`）をダウンロードします。
2. **`Mac Legacy Inspector.app`** を `アプリケーション` フォルダへドラッグします。
3. **初回起動時（未公証・アドホック署名版の場合）**:
   - macOS 15 以降で警告が表示された場合は、**システム設定 → プライバシーとセキュリティ** を開き、下部の「セキュリティ」欄から **「このまま開く」** をクリックして起動してください。
   - （Developer ID 署名・公証済みビルドでは警告なしでそのまま起動します）

---

## ソースからのビルド＆パッケージ作成

```bash
./build.sh          # Mac Legacy Inspector.app をビルド
./release-check.sh  # 公開前のセキュリティ・署名・対応OS検査
./package.sh        # dist/ 配下に .dmg / .zip / SHA256SUMS.txt を生成
```

---

## データ保存場所とアンインストール

### 設定・データの保存場所
1. **仕分け結果・キャッシュ・ログ**:
   - `~/Library/Application Support/Mac Legacy Inspector/`
     - `decisions.json`（仕分け結果・メモ）
     - `scan_result.json`（前回のスキャン結果キャッシュ）
     - `scan.log`（スキャンログ）
2. **アプリ設定（言語設定・ウィンドウ状態など）**:
   - `~/Library/Preferences/com.iorisoft.mac-legacy-inspector.plist`
3. **ウィンドウ復元状態**（macOS が自動作成する場合あり）:
   - `~/Library/Saved Application State/com.iorisoft.mac-legacy-inspector.savedState`

### 設定とデータだけ初期化（クリーンリセット）
MLI を終了した状態でターミナルから実行します：

```bash
rm -rf "$HOME/Library/Application Support/Mac Legacy Inspector"
defaults delete com.iorisoft.mac-legacy-inspector 2>/dev/null || true
rm -rf "$HOME/Library/Saved Application State/com.iorisoft.mac-legacy-inspector.savedState"
```

### 完全アンインストール
MLI を終了した状態で `/Applications/Mac Legacy Inspector.app` をゴミ箱へ移すか、ターミナルから以下を実行します：

```bash
rm -rf "/Applications/Mac Legacy Inspector.app"
rm -rf "$HOME/Library/Application Support/Mac Legacy Inspector"
defaults delete com.iorisoft.mac-legacy-inspector 2>/dev/null || true
rm -rf "$HOME/Library/Saved Application State/com.iorisoft.mac-legacy-inspector.savedState"
```

---

## ロードマップ

- **`v1.x.x` — MLI (Mac Legacy Inspector)**: 調査・仕分け・ゴミ箱移動スクリプト書き出し版（本リポジトリ）
- **`v2.0.0〜` — MLIC (Mac Legacy Inspector and Cleaner)**: アプリ本体に隔離・クリーニング機能を搭載する別リポジトリ版（予定）

---

## ライセンス

MIT License — Copyright (c) 2026 IORI SOFT（詳細は [LICENSE](./LICENSE) を参照）。
