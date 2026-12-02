(() => {
  const I18N = {
    en: {
      page_title: "Mac Legacy Inspector (MLI) — Audit Legacy Intel Apps & Leftovers on Apple Silicon",
      nav_features: "Features",
      nav_workflow: "How to Use",
      nav_disclaimer: "Disclaimer",
      nav_download: "Download",
      hero_badge: "v1.6.2 • macOS 14.0+ • Apple Silicon • MIT Open Source",
      hero_h1_a: "Audit & triage legacy Intel-only apps ",
      hero_h1_b: "on Apple Silicon",
      hero_lead: "A tool that helps you identify unnecessary files across 8 categories—including Intel-only apps, launch agents/daemons, legacy system extensions, and kernel extensions—by combining macOS System Report findings with direct Mach-O (Mach Object) binary inspection, and generates a reviewable Trash-move script (.txt).",
      btn_download_dmg: "Download DMG",
      btn_github: "View on GitHub",
      hero_meta_1: "Zero Python / Xcode CLT",
      hero_meta_2: "100% offline & local",
      hero_meta_3: "SHA-256 Checksums",
      tab_top: "Top Menu",
      tab_list: "Triage & Detail View",
      tab_theme_dark: "Dark Appearance",
      tab_theme_light: "Light Appearance",
      preview_note: "* Interactive UI preview using sample dummy items",
      sec0_title: "Interface Preview",
      sec0_desc: "Click tabs to preview Top Menu, 3-Pane Triage View, and Light/Dark appearance",
      sec1_title: "Scan Targets & Capabilities",
      sec1_desc: "Direct Mach-O binary inspection combined with macOS System Report comparison",
      st_1_t: "Applications",
      st_1_p: "/Applications & ~/Applications Intel-only / 32-bit binaries and stale apps.",
      st_2_t: "LaunchAgents & Daemons",
      st_2_p: "User and system launchd plists, missing targets, and live registration state.",
      st_3_t: "KEXTs & SystemExtensions",
      st_3_p: "Legacy kernel extensions and system extensions with live load status.",
      st_4_t: "/usr/local Tools",
      st_4_p: "Old Intel Homebrew leftovers and standalone CLI binaries in /usr/local.",
      st_5_t: "Frameworks & Helpers",
      st_5_p: "/Library/Frameworks and /Library/PrivilegedHelperTools legacy binaries.",
      st_6_t: "Plug-Ins & PrefPanes",
      st_6_p: "Audio/Internet/QuickLook plug-ins and legacy System Settings panes.",
      st_7_t: "Application Support",
      st_7_p: "Orphaned support folders whose parent app is no longer installed.",
      st_8_t: "System Report & pkgutil",
      st_8_p: "Cross-checks system_profiler SPApplicationsDataType and third-party package receipts.",
      sec2_title: "How to Use",
      sec2_desc: "4-step workflow from read-only scan to Trash-move script execution",
      wf_1_tag: "MLI",
      wf_1_t: "1. Scan Target Files",
      wf_1_p: "Click Start Scan to audit all 8 categories and cross-check with System Report. Read-only—no files are modified.",
      wf_2_tag: "User",
      wf_2_t: "2. Mark Delete / Keep / Unset (−)",
      wf_2_p: "Review reasons and details, then click each row to mark items as Delete, Keep, or Unset (−).",
      wf_3_tag: "MLI",
      wf_3_t: "3. Generate Trash-Move Script",
      wf_3_p: "Export a reviewable .txt bash script for Delete-marked items, with an exit 1 lock, unique Trash batch folder, and manifest.txt.",
      wf_4_tag: "User",
      wf_4_t: "4. Run Trash-Move Script",
      wf_4_p: "Inspect every path in the script, remove the lock line, and run it in Terminal to move target files into Finder Trash.",
      disclaimer_title: "Disclaimer",
      disclaimer_desc: "MLI does not delete files directly; script execution is the user's responsibility",
      disclaimer_body: "MLI only performs read-only scanning and generates a Trash-move script (.txt); it never deletes files directly. Reviewing, unlocking, and executing the script—and moving or deleting target files—is solely the user's responsibility. IORI SOFT assumes no liability whatsoever for any data loss, app malfunction, system issue, or other damages arising from the use of MLI or any generated script. Always inspect every target path yourself and keep backups before execution.",
      sec3_title: "Download & First Launch",
      sec3_desc: "macOS 14.0 (Sonoma) or later • Apple Silicon • MIT License",
      dl_card_1_t: "Direct Download (v1.6.2)",
      dl_card_1_p: "Choose DMG for drag-and-drop installation into /Applications, or ZIP for quick extraction.",
      dl_card_2_t: "First Launch (macOS Gatekeeper)",
      dl_card_2_li1: "MLI is currently ad-hoc signed (not notarized by Apple).",
      dl_card_2_li2: "Double-click Mac Legacy Inspector.app in /Applications once.",
      dl_card_2_li3: "If macOS blocks it, open System Settings → Privacy & Security, scroll down, and click \"Open Anyway\".",
      dl_card_2_li4: "Verify integrity anytime with SHA256SUMS.txt.",
      sec4_title: "Data Storage & Uninstall",
      sec4_desc: "Standard user locations only—no background daemons installed",
      data_card_1_t: "Where MLI Stores Data",
      data_li_1: "Decisions, scan cache & logs: ~/Library/Application Support/Mac Legacy Inspector/",
      data_li_2: "App preferences: ~/Library/Preferences/com.iorisoft.mac-legacy-inspector.plist",
      data_li_3: "Saved window state: ~/Library/Saved Application State/com.iorisoft.mac-legacy-inspector.savedState",
      data_card_2_t: "Clean Reset or Complete Uninstall",
      data_card_2_p: "Quit MLI, then run in Terminal:",
      code_reset_label: "Clean Reset (Keep App)",
      code_uninstall_label: "Complete Uninstall",
      copy_btn: "Copy",
      copied_btn: "Copied!",
      footer_copy: "© 2026 IORI SOFT — Released under the MIT License."
    },
    ja: {
      page_title: "Mac Legacy Inspector (MLI) — Apple Silicon Mac の古い Intel アプリ・残骸を可視化",
      nav_features: "調査対象",
      nav_workflow: "使い方",
      nav_disclaimer: "免責事項",
      nav_download: "ダウンロード",
      hero_badge: "v1.6.2 • macOS 14.0+ • Apple Silicon • MIT オープンソース",
      hero_h1_a: "Apple Silicon Mac の古い Intel 専用アプリを",
      hero_h1_b: "棚卸し・仕分け",
      hero_lead: "Intel専用アプリや、常駐設定、古いシステム拡張、カーネル拡張など、8項目に関してファイルを洗い出し、ストレージから不要なファイルをなくすお手伝いをします。システムレポートの指摘とこのツール独自（Mach-O：Mach Object）解析により、不要項目を一覧化。ゴミ箱移動スクリプト (.txt) を作成します。",
      btn_download_dmg: "DMGダウンロード",
      btn_github: "GitHub で見る",
      hero_meta_1: "Python / Xcode CLT 不要",
      hero_meta_2: "完全ローカル動作",
      hero_meta_3: "SHA-256 チェックサム",
      tab_top: "トップ（メニュー一覧）",
      tab_list: "一覧・仕分け画面",
      tab_theme_dark: "ダーク表示",
      tab_theme_light: "ライト表示",
      preview_note: "※ ダミー項目による画面プレビュー（クリックで切替可能）",
      sec0_title: "画面イメージ（プレビュー）",
      sec0_desc: "トップメニュー・一覧/仕分け画面・ライト/ダーク表示をクリックで切り替えられます",
      sec1_title: "調査対象と主な機能",
      sec1_desc: "MLI 直接バイナリ解析と macOS システムレポートの突合・稼働状態チェック",
      st_1_t: "アプリケーション",
      st_1_p: "/Applications や ~/Applications の Intel 専用・32bit・長期未更新アプリ。",
      st_2_t: "LaunchAgents / Daemons",
      st_2_p: "ユーザー・システム双方の常駐設定、リンク切れ plist、実際の登録状態。",
      st_3_t: "KEXT / SystemExtensions",
      st_3_p: "古いカーネル拡張・システム拡張と、現在のロード状態。",
      st_4_t: "/usr/local 配下",
      st_4_p: "旧 Intel Homebrew の残骸や /usr/local の古い CLI バイナリ。",
      st_5_t: "Framework / ヘルパー",
      st_5_p: "/Library/Frameworks や PrivilegedHelperTools のレガシーバイナリ。",
      st_6_t: "Plug-Ins / 環境設定ペイン",
      st_6_p: "Audio・Internet・QuickLook プラグインや古い環境設定ペイン。",
      st_7_t: "Application Support",
      st_7_p: "本体アプリが消えたあとに取り残された孤立サポートフォルダ。",
      st_8_t: "システムレポート・pkgutil",
      st_8_p: "system_profiler との突合比較およびサードパーティ製パッケージ履歴を関連付け。",
      sec2_title: "使い方（4ステップ）",
      sec2_desc: "スキャンからゴミ箱移動スクリプトの実行までの流れ",
      wf_1_tag: "MLI",
      wf_1_t: "1. 対象ファイルのスキャン",
      wf_1_p: "「スキャン開始」ボタンを押し、8カテゴリの対象ファイルとシステムレポートを横断スキャンします（読み取り専用）。",
      wf_2_tag: "ユーザー",
      wf_2_t: "2. 削除・残す・未確認（−）のマーキング",
      wf_2_p: "判定根拠や詳細を確認しながら、各項目を 1 クリックで「削除 / 残す / 未確認（−）」に仕分けします。",
      wf_3_tag: "MLI",
      wf_3_t: "3. ゴミ箱移動スクリプトの生成",
      wf_3_p: "「削除」を付けた項目から、先頭ロック (exit 1)・一意な退避フォルダ・manifest.txt 付きの .txt スクリプトを作成します。",
      wf_4_tag: "ユーザー",
      wf_4_t: "4. ゴミ箱移動の実施",
      wf_4_p: "作成したスクリプトの中身を目視確認し、安全ロックを解除してターミナルで実行すると、対象ファイルがゴミ箱へ移動されます。",
      disclaimer_title: "免責事項",
      disclaimer_desc: "MLI はファイルを削除しません。スクリプトの実行と対象ファイルの移動はユーザーの責任です",
      disclaimer_body: "MLI 本体の動作は読み取り専用のスキャンとゴミ箱移動スクリプト (.txt) の作成までであり、アプリ内からファイルを削除することは一切ありません。作成されたスクリプトの内容確認・ロック解除・実行、および対象ファイルの移動・削除はすべてユーザー自身の判断と責任で行ってください。本アプリおよび作成したスクリプトの使用により、データの消失、アプリの動作不良、システム障害その他いかなる不具合・損害が発生した場合であっても、開発者（IORI SOFT）は一切の責任を負いません。",
      sec3_title: "ダウンロードと初回起動",
      sec3_desc: "macOS 14.0 (Sonoma) 以降 • Apple Silicon 対応 • MIT ライセンス",
      dl_card_1_t: "直接ダウンロード (v1.6.2)",
      dl_card_1_p: "/Applications へドラッグ＆ドロップできる DMG 版と、すぐ展開できる ZIP 版を用意しています。",
      dl_card_2_t: "初回起動の手順（macOS Gatekeeper）",
      dl_card_2_li1: "現在アドホック署名版のため、初回のみ macOS の警告が出ます。",
      dl_card_2_li2: "/Applications にコピーした Mac Legacy Inspector.app を一度ダブルクリックします。",
      dl_card_2_li3: "「開けません」と表示されたら、システム設定 → プライバシーとセキュリティ を開き、下部の「このまま開く」をクリックします。",
      dl_card_2_li4: "ダウンロードしたファイルの整合性は SHA256SUMS.txt で検証できます。",
      sec4_title: "データ保存場所とアンインストール",
      sec4_desc: "保存場所は macOS 標準のユーザー領域のみ（常駐プロセスは登録しません）",
      data_card_1_t: "設定・データの保存場所",
      data_li_1: "仕分け結果・キャッシュ・ログ: ~/Library/Application Support/Mac Legacy Inspector/",
      data_li_2: "アプリ設定（言語・ウィンドウ状態）: ~/Library/Preferences/com.iorisoft.mac-legacy-inspector.plist",
      data_li_3: "ウィンドウ復元状態: ~/Library/Saved Application State/com.iorisoft.mac-legacy-inspector.savedState",
      data_card_2_t: "初期化・完全アンインストール",
      data_card_2_p: "MLI を終了した状態でターミナルから実行します：",
      code_reset_label: "設定・データのみ初期化（アプリ本体は残す）",
      code_uninstall_label: "完全アンインストール",
      copy_btn: "コピー",
      copied_btn: "コピーしました",
      footer_copy: "© 2026 IORI SOFT — MIT ライセンスで公開されています。"
    }
  };

  const DUMMY_ITEMS = [
    {
      num: 1, name: "LegacyScanner.app", catJa: "アプリ", catEn: "Applications",
      arch: "Intel (x86_64)", ageJa: "約6.4年前", ageEn: "~6.4 yrs ago", size: "42.8 MB",
      path: "/Applications/LegacyScanner.app", state: "del",
      reasonJa: "Intel 専用 (x86_64) アプリ。最終更新から 6 年以上経過。",
      reasonEn: "Intel-only (x86_64) app. Last modified 6+ years ago."
    },
    {
      num: 2, name: "old-cli-tool", catJa: "/usr/local/bin", catEn: "/usr/local/bin",
      arch: "Intel (x86_64)", ageJa: "約5.2年前", ageEn: "~5.2 yrs ago", size: "1.4 MB",
      path: "/usr/local/bin/old-cli-tool", state: "keep",
      reasonJa: "Intel 専用 (x86_64) コマンド。最終更新から 5 年以上経過。",
      reasonEn: "Intel-only (x86_64) CLI binary. Last modified 5+ years ago."
    },
    {
      num: 3, name: "com.example.updater.plist", catJa: "LaunchAgents", catEn: "LaunchAgents",
      arch: "Missing Target", ageJa: "約4.8年前", ageEn: "~4.8 yrs ago", size: "612 bytes",
      path: "~/Library/LaunchAgents/com.example.updater.plist", state: "del",
      reasonJa: "起動先バイナリが存在しないリンク切れ常駐設定。",
      reasonEn: "Broken launchd plist whose target executable no longer exists."
    },
    {
      num: 4, name: "LegacyUSBDriver.kext", catJa: "カーネル拡張 (KEXT)", catEn: "KEXT",
      arch: "Intel (x86_64)", ageJa: "約7.1年前", ageEn: "~7.1 yrs ago", size: "248 KB",
      path: "/Library/Extensions/LegacyUSBDriver.kext", state: "none",
      reasonJa: "未ロードの Intel 専用カーネル拡張 (KEXT)。",
      reasonEn: "Unloaded Intel-only kernel extension (KEXT)."
    }
  ];

  let currentLang = "en";
  let currentView = "top";
  let isDark = true;
  let selectedIdx = 0;

  function detectLang() {
    const saved = localStorage.getItem("mli_web_lang");
    if (saved === "ja" || saved === "en") return saved;
    const nav = (navigator.language || "en").toLowerCase();
    return nav.startsWith("ja") ? "ja" : "en";
  }

  function renderAppPreview() {
    const win = document.getElementById("mli-win");
    const pane = document.getElementById("mli-main-pane");
    const sbTop = document.getElementById("sb-btn-top");
    const sbTotal = document.getElementById("sb-btn-total");
    const themeBtn = document.getElementById("btn-toggle-theme");
    if (!win || !pane) return;

    win.classList.toggle("is-dark", isDark);
    if (themeBtn) {
      themeBtn.textContent = isDark ? I18N[currentLang].tab_theme_light : I18N[currentLang].tab_theme_dark;
    }

    const ja = currentLang === "ja";
    document.getElementById("tb-intel-lbl").textContent = ja ? "Intel 専用のみ表示" : "Intel Only";
    document.getElementById("sb-sec-1").textContent = ja ? "調査結果" : "Scan Results";
    document.getElementById("sb-sec-2").textContent = ja ? "判定で絞り込み" : "Assessment";
    document.getElementById("sb-sec-3").textContent = ja ? "あなたの仕分け" : "Your Triage";
    document.getElementById("sb-lbl-top").textContent = ja ? "トップ（メニュー一覧）" : "Top Menu";
    document.getElementById("sb-lbl-total").textContent = ja ? "合計 (MLI+システム…)" : "Total (MLI + SysRep…)";
    document.getElementById("sb-lbl-mli").textContent = ja ? "MLI調査結果" : "MLI Scan Results";
    document.getElementById("sb-lbl-sr").textContent = ja ? "システムレポート" : "System Report";
    document.getElementById("sb-lbl-delcand").textContent = ja ? "削除候補" : "Delete Candidates";
    document.getElementById("sb-lbl-review").textContent = ja ? "要確認" : "Needs Review";
    document.getElementById("sb-lbl-caution").textContent = ja ? "削除注意 (稼働/登録)" : "Caution (Active)";
    document.getElementById("sb-lbl-del").textContent = ja ? "削除" : "Delete";
    document.getElementById("sb-lbl-keep").textContent = ja ? "残す" : "Keep";

    sbTop.classList.toggle("is-active", currentView === "top");
    sbTotal.classList.toggle("is-active", currentView === "list");

    if (currentView === "top") {
      pane.innerHTML = `
        <div class="mli-top-pane">
          <div class="mli-top-hero">
            <div>
              <h4>${ja ? "Apple Silicon Mac に残っている古い Intel 専用アプリや常駐設定、残骸ファイルを棚卸し・仕分けするツールです。" : "Audit and triage legacy Intel-only apps, launch agents/daemons, and leftovers on your Apple Silicon Mac."}</h4>
              <p>${ja ? "各カードをクリックすると該当メニューへ移動します。一覧右端の「− / 削除 / 残す」で仕分け後、ゴミ箱移動スクリプト (.txt) を書き出せます。" : "Click any card to open its list. Triage with \"− / Del / Keep\" on each row, then export a Trash-move script (.txt)."}</p>
            </div>
            <button type="button" class="mli-rescan-btn">${ja ? "再スキャン" : "Rescan"}</button>
          </div>
          <div class="mli-group-hd">
            <span class="mli-group-num">1</span>
            <span>${ja ? "調査結果" : "Scan Results"}</span>
            <span class="mli-group-sub">${ja ? "MLI 直接スキャンと macOS システムレポートの全体・比較結果" : "Combined MLI direct scan and macOS System Report comparison"}</span>
          </div>
          <div class="mli-tile-grid">
            <div class="mli-tile">
              <div class="mli-tile-top"><span>${ja ? "合計 (MLI+システムレポート)" : "Total (MLI + System Report)"}</span><span style="color:#4f46e5">84</span></div>
              <div class="mli-tile-desc">${ja ? "MLI 調査結果とシステムレポートのみを重複なしで合わせた全件一覧です。" : "Deduplicated union of all MLI items and System Report-only Intel apps."}</div>
            </div>
            <div class="mli-tile">
              <div class="mli-tile-top"><span>${ja ? "MLI調査結果" : "MLI Scan Results"}</span><span style="color:#0284c7">76</span></div>
              <div class="mli-tile-desc">${ja ? "アプリ・/usr/local・KEXT・常駐設定・Application Support 等の全件です。" : "All items found by MLI direct scan across apps, daemons, KEXTs, and leftovers."}</div>
            </div>
            <div class="mli-tile">
              <div class="mli-tile-top"><span>${ja ? "システムレポート (Intel+32bit)" : "System Report (Intel+32-bit)"}</span><span style="color:#0d9488">27</span></div>
              <div class="mli-tile-desc">${ja ? "macOS 標準のシステムレポート (system_profiler) が検出した全件です。" : "All Intel and 32-bit apps reported by macOS System Report."}</div>
            </div>
            <div class="mli-tile">
              <div class="mli-tile-top"><span>${ja ? "両方で一致" : "Matched Both"}</span><span style="color:#16a34a">19</span></div>
              <div class="mli-tile-desc">${ja ? "MLI とシステムレポートの両方で検出された Intel 専用アプリです。" : "Intel-only apps detected by both MLI and macOS System Report."}</div>
            </div>
          </div>
          <div class="mli-group-hd">
            <span class="mli-group-num">2</span>
            <span>${ja ? "判定で絞り込み" : "Filter by Assessment"}</span>
            <span class="mli-group-sub">${ja ? "古さ・稼働状況に基づく自動分類" : "Automatic classification based on age and runtime status"}</span>
          </div>
          <div class="mli-tile-grid">
            <div class="mli-tile">
              <div class="mli-tile-top"><span>${ja ? "削除候補" : "Delete Candidates"}</span><span style="color:#dc2626">10</span></div>
              <div class="mli-tile-desc">${ja ? "停止中かつ Intel 専用＋3年以上未更新、リンク切れ常駐設定など。" : "Stopped Intel-only items older than 3 years, broken plists, unloaded KEXTs."}</div>
            </div>
            <div class="mli-tile">
              <div class="mli-tile-top"><span>${ja ? "要確認" : "Needs Review"}</span><span style="color:#d97706">44</span></div>
              <div class="mli-tile-desc">${ja ? "3年以内に更新のある Intel 専用項目や、人間の判断が必要な項目。" : "Recently updated Intel-only items or leftovers requiring manual review."}</div>
            </div>
          </div>
        </div>
      `;
    } else {
      const item = DUMMY_ITEMS[selectedIdx] || DUMMY_ITEMS[0];
      const rowsHtml = DUMMY_ITEMS.map((it, idx) => {
        const pillClass = it.state === "del" ? "p-del" : (it.state === "keep" ? "p-keep" : "p-none");
        const pillText = it.state === "del" ? (ja ? "削除" : "Del") : (it.state === "keep" ? (ja ? "残す" : "Keep") : "−");
        return `
          <div class="mli-row ${idx === selectedIdx ? "is-selected" : ""}" data-row-idx="${idx}">
            <span class="mli-row-num">${it.num}</span>
            <div class="mli-row-mid">
              <div class="mli-row-line1">
                <span class="mli-badge-delcand">${ja ? "削除候補" : "Delete"}</span>
                <span class="mli-row-name">${it.name}</span>
              </div>
              <div class="mli-row-sub">${ja ? it.catJa : it.catEn} • ${it.arch} • ${ja ? it.ageJa : it.ageEn}</div>
            </div>
            <div class="mli-row-right">
              <span class="mli-row-size">${it.size}</span>
              <span class="mli-pill ${pillClass}">${pillText}</span>
            </div>
          </div>
        `;
      }).join("");

      pane.innerHTML = `
        <div class="mli-split">
          <div class="mli-list-pane">
            <div class="mli-search-row">
              <div class="mli-search-box">${ja ? "名前・パス・根拠で検索..." : "Search by name, path, reason..."}</div>
              <div class="mli-sort-box">${ja ? "推奨度順 ▾" : "Recommended ▾"}</div>
            </div>
            <div class="mli-bulk-row">
              <span>${ja ? "表示: 84 件 • MLI 合計 2.92 GB" : "Showing: 84 • MLI Total 2.92 GB"}</span>
              <div class="mli-bulk-btns">
                <span class="mli-bulk-btn">${ja ? "全選択(削除)" : "Select All (Del)"}</span>
                <span class="mli-bulk-btn">${ja ? "全解除" : "Clear All"}</span>
              </div>
            </div>
            ${rowsHtml}
          </div>
          <div class="mli-detail-pane">
            <div class="mli-det-tags">
              <span class="mli-det-tag t-red">${ja ? "削除候補" : "Delete"}</span>
              <span class="mli-det-tag">${item.arch}</span>
              <span class="mli-det-tag">${ja ? "停止" : "Stopped"}</span>
            </div>
            <h4 class="mli-det-name">${item.name}</h4>
            <div class="mli-det-box">
              <div class="mli-det-box-title">${ja ? "仕分け（削除承認）" : "Triage"}</div>
              <div class="mli-det-btns">
                <div class="mli-det-btn-del">${ja ? "削除" : "Delete"}</div>
                <div class="mli-det-btn-keep">${ja ? "残す" : "Keep"}</div>
              </div>
            </div>
            <div class="mli-reason-box">
              <div class="mli-reason-hd">${ja ? "判定根拠" : "Assessment Reason"}</div>
              <div>${ja ? item.reasonJa : item.reasonEn}</div>
            </div>
            <div class="mli-det-actions">
              <span class="mli-det-act">${ja ? "Finder で表示" : "Reveal in Finder"}</span>
              <span class="mli-det-act">${ja ? "パスをコピー" : "Copy Path"}</span>
              <span class="mli-det-act">${ja ? "AI に相談コピー" : "Copy AI Prompt"}</span>
            </div>
            <div class="mli-det-meta">
              ${ja ? "フルパス" : "Full Path"}
              <strong>${item.path}</strong>
              ${ja ? "容量" : "Size"}: ${item.size}
            </div>
          </div>
        </div>
      `;

      pane.querySelectorAll(".mli-row[data-row-idx]").forEach(row => {
        row.addEventListener("click", () => {
          selectedIdx = Number(row.getAttribute("data-row-idx"));
          renderAppPreview();
        });
      });
    }
  }

  function applyLang(lang) {
    currentLang = lang;
    localStorage.setItem("mli_web_lang", lang);
    document.documentElement.lang = lang;
    const dict = I18N[lang];
    document.title = dict.page_title;

    document.querySelectorAll("[data-i18n]").forEach(el => {
      const key = el.getAttribute("data-i18n");
      if (dict[key]) el.textContent = dict[key];
    });

    document.querySelectorAll(".lang-btn").forEach(btn => {
      btn.classList.toggle("is-active", btn.getAttribute("data-lang") === lang);
    });

    renderAppPreview();
  }

  document.addEventListener("DOMContentLoaded", () => {
    document.querySelectorAll(".lang-btn").forEach(btn => {
      btn.addEventListener("click", () => applyLang(btn.getAttribute("data-lang")));
    });

    document.querySelectorAll(".preview-tab[data-view]").forEach(btn => {
      btn.addEventListener("click", () => {
        currentView = btn.getAttribute("data-view");
        document.querySelectorAll(".preview-tab[data-view]").forEach(b => b.classList.remove("is-active"));
        btn.classList.add("is-active");
        renderAppPreview();
      });
    });

    document.getElementById("sb-btn-top")?.addEventListener("click", () => {
      currentView = "top";
      document.querySelectorAll(".preview-tab[data-view]").forEach(b => b.classList.toggle("is-active", b.getAttribute("data-view") === "top"));
      renderAppPreview();
    });
    document.getElementById("sb-btn-total")?.addEventListener("click", () => {
      currentView = "list";
      document.querySelectorAll(".preview-tab[data-view]").forEach(b => b.classList.toggle("is-active", b.getAttribute("data-view") === "list"));
      renderAppPreview();
    });

    document.getElementById("btn-toggle-theme")?.addEventListener("click", () => {
      isDark = !isDark;
      renderAppPreview();
    });

    document.querySelectorAll(".copy-btn[data-copy-target]").forEach(btn => {
      btn.addEventListener("click", async () => {
        const target = document.getElementById(btn.getAttribute("data-copy-target"));
        if (!target) return;
        try {
          await navigator.clipboard.writeText(target.textContent.trim());
          btn.textContent = I18N[currentLang].copied_btn;
          setTimeout(() => {
            btn.textContent = I18N[currentLang].copy_btn;
          }, 1800);
        } catch (_) {}
      });
    });

    applyLang(detectLang());

    // Interactive 2D spring-drag + spin for the cloud mascot!
    const cloud = document.getElementById("mascot-cloud");
    if (cloud) {
      let x = 0, y = 0;
      let vx = 0, vy = 0;
      let angle = 0, va = 0;
      let dragging = false;
      let startClientX = 0, startClientY = 0;
      let lastClientX = 0, lastClientY = 0;
      let totalDist = 0;
      let rafId = null;

      function tick() {
        if (!dragging) {
          // Spring physics back to (0, 0) + nearest upright 360deg
          const k = 0.14;
          const damp = 0.82;
          vx = (vx - x * k) * damp;
          vy = (vy - y * k) * damp;
          x += vx;
          y += vy;

          angle += va;
          va *= 0.92;
          const targetAngle = Math.round(angle / 360) * 360;
          const aDiff = targetAngle - angle;
          if (Math.abs(va) < 1.2) {
            va += aDiff * 0.08;
            va *= 0.84;
          }

          const settled =
            Math.abs(x) < 0.15 && Math.abs(y) < 0.15 &&
            Math.abs(vx) < 0.15 && Math.abs(vy) < 0.15 &&
            Math.abs(aDiff) < 0.3 && Math.abs(va) < 0.15;

          if (settled) {
            x = 0; y = 0; vx = 0; vy = 0;
            angle = targetAngle; va = 0;
            cloud.style.transform = `translate3d(0px, 0px, 0) rotate(${angle}deg)`;
            rafId = null;
            return;
          }
        }

        const speed = Math.min(24, Math.hypot(vx, vy));
        const scaleX = dragging ? 1.05 : 1 + speed * 0.004;
        const scaleY = dragging ? 1.05 : 1 - speed * 0.003;
        cloud.style.transform =
          `translate3d(${x.toFixed(1)}px, ${y.toFixed(1)}px, 0) rotate(${angle.toFixed(1)}deg) scale(${scaleX.toFixed(3)}, ${scaleY.toFixed(3)})`;
        rafId = requestAnimationFrame(tick);
      }

      function startLoop() {
        if (!rafId) rafId = requestAnimationFrame(tick);
      }

      cloud.addEventListener("pointerdown", e => {
        dragging = true;
        totalDist = 0;
        vx = 0; vy = 0; va = 0;
        startClientX = e.clientX - x;
        startClientY = e.clientY - y;
        lastClientX = e.clientX;
        lastClientY = e.clientY;
        cloud.classList.add("is-dragging");
        cloud.setPointerCapture(e.pointerId);
        startLoop();
      });

      cloud.addEventListener("pointermove", e => {
        if (!dragging) return;
        const dx = e.clientX - lastClientX;
        const dy = e.clientY - lastClientY;
        lastClientX = e.clientX;
        lastClientY = e.clientY;
        totalDist += Math.hypot(dx, dy);

        // Soft rubber-band clamp so it can swing freely up/down/left/right
        const rawX = e.clientX - startClientX;
        const rawY = e.clientY - startClientY;
        const maxRange = 95;
        x = Math.max(-maxRange, Math.min(maxRange, rawX));
        y = Math.max(-maxRange, Math.min(maxRange, rawY));

        // Follow motion with lively tilt & swirl rotation
        vx = dx * 0.7;
        vy = dy * 0.7;
        const swirl = (dx * 0.85) + (dy * (x >= 0 ? 0.35 : -0.35));
        angle += swirl;
        va = swirl * 0.65;
      });

      function endDrag() {
        if (!dragging) return;
        dragging = false;
        cloud.classList.remove("is-dragging");
        if (totalDist < 6) {
          // Cheerful bounce + 360 spin on a simple click/tap
          vy = -12;
          va = 22;
        }
        startLoop();
      }

      cloud.addEventListener("pointerup", endDrag);
      cloud.addEventListener("pointercancel", endDrag);
    }
  });
})();
