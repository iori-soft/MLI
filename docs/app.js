(() => {
  const I18N = {
    en: {
      page_title: "Mac Legacy Inspector (MLI) — Audit Legacy Intel Apps & Leftovers on Apple Silicon",
      nav_features: "Features",
      nav_workflow: "Safety",
      nav_download: "Download",
      nav_uninstall: "Uninstall",
      hero_badge: "v1.6.2 • macOS 14.0+ • Apple Silicon • MIT Open Source",
      hero_h1_1: "See every legacy Intel app",
      hero_h1_2: "and leftover on your Mac.",
      hero_lead: "Mac Legacy Inspector (MLI) is a 100% native Swift macOS app that audits Intel-only binaries, LaunchAgents/Daemons, KEXTs, /usr/local tools, and orphaned files—without ever deleting anything automatically.",
      btn_download_dmg: "Download DMG (v1.6.2)",
      btn_github: "View on GitHub",
      hero_meta_1: "Zero Python / Xcode CLT required",
      hero_meta_2: "100% offline & local",
      hero_meta_3: "SHA-256 Checksums",
      mock_pill: "Intel Only",
      mock_sb_1: "Delete Candidates",
      mock_sb_2: "Caution (Active)",
      mock_sb_3: "System Report Only",
      mock_footer: "Read-only audit • Export safe Trash-move script (.txt)",
      eyebrow_why: "Key Capabilities",
      why_title: "Built for safe, thorough Apple Silicon cleanup.",
      why_lead: "Migrating from Intel Macs leaves behind hidden daemons, KEXTs, plug-ins, and old Intel binaries. MLI inspects them all in seconds.",
      feat_1_t: "100% Native Swift Engine",
      feat_1_p: "Reads Mach-O & FAT headers directly in Swift. Runs cleanly on a fresh macOS install with zero Python or Xcode Command Line Tools.",
      feat_2_t: "System Report Cross-Check",
      feat_2_p: "Compares direct filesystem scans against system_profiler SPApplicationsDataType so even deeply nested Intel apps never slip through.",
      feat_3_t: "Zero Risk Inside the App",
      feat_3_p: "MLI never modifies or deletes your files. Triage items with 1-click Delete / Keep toggles, then review and run the exported Trash-move script.",
      eyebrow_scan: "8 Scan Categories",
      scan_title: "Deep coverage across macOS.",
      scan_lead: "Checks runtime status (ps, launchctl, kextstat, systemextensionsctl) and code signatures so active components are always flagged as Caution.",
      st_1_t: "Applications",
      st_1_p: "/Applications & ~/Applications Intel-only / 32-bit binaries and stale apps.",
      st_2_t: "LaunchAgents & Daemons",
      st_2_p: "User and system launchd plists, broken targets, and live registration state.",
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
      st_8_t: "Package Receipts",
      st_8_p: "Third-party installer history via pkgutil cross-referenced with scan items.",
      eyebrow_wf: "Safety-First Workflow",
      wf_title: "Three steps. Reversible at every stage.",
      wf_lead: "No blind one-click deletion. You stay in complete control from scan to Finder Trash.",
      wf_1_t: "Scan (Read-Only)",
      wf_1_p: "MLI scans your Mac in seconds and classifies items into Caution (Active), Delete Candidates, and Needs Review.",
      wf_2_t: "Triage with 1 Click",
      wf_2_p: "Cycle each row between Delete, Keep, and Unset. Active items are protected, and Keep items are immune to Select All.",
      wf_3_t: "Safe Trash-Move Script",
      wf_3_p: "Exports a .txt bash script with a 1-line exit 1 safety lock, unique mktemp Trash batch folder, manifest.txt restore map, and same-volume guard.",
      eyebrow_dl: "Download & Install",
      dl_title: "Get Mac Legacy Inspector v1.6.2",
      dl_lead: "Free & open source under the MIT License. Requires Apple Silicon Mac running macOS 14.0 (Sonoma) or later.",
      dl_card_1_t: "Direct Download",
      dl_card_1_p: "Choose DMG for drag-and-drop installation into /Applications, or ZIP for quick extraction.",
      dl_card_2_t: "First Launch (macOS Gatekeeper)",
      dl_card_2_li1: "MLI is currently ad-hoc signed (not notarized by Apple).",
      dl_card_2_li2: "Double-click Mac Legacy Inspector.app in /Applications once.",
      dl_card_2_li3: "If macOS blocks it, open System Settings → Privacy & Security, scroll down, and click \"Open Anyway\".",
      dl_card_2_li4: "Verify integrity anytime with SHA256SUMS.txt.",
      eyebrow_data: "Data Storage & Uninstall",
      data_title: "Transparent storage. Clean uninstall.",
      data_lead: "MLI keeps all of its own data in standard macOS user locations and never scatters background daemons.",
      data_card_1_t: "Where MLI Stores Data",
      data_li_1: "Triage decisions, scan cache & logs: ~/Library/Application Support/Mac Legacy Inspector/",
      data_li_2: "App preferences (language & window): ~/Library/Preferences/com.iorisoft.mac-legacy-inspector.plist",
      data_li_3: "Saved window state: ~/Library/Saved Application State/com.iorisoft.mac-legacy-inspector.savedState",
      data_card_2_t: "Reset or Complete Uninstall",
      data_card_2_p: "Quit MLI, then run in Terminal to reset all settings/data or uninstall completely.",
      code_reset_label: "Clean Reset (Keep App)",
      code_uninstall_label: "Complete Uninstall",
      copy_btn: "Copy",
      copied_btn: "Copied!",
      eyebrow_rm: "Roadmap",
      rm_title: "Two clear editions.",
      rm_1_badge: "Available Now — v1.6.2",
      rm_1_t: "MLI (Mac Legacy Inspector)",
      rm_1_p: "Read-only inspection, triage, System Report comparison, and safe Trash-move script export (this repository).",
      rm_2_badge: "Planned — v2.0.0+",
      rm_2_t: "MLIC (Mac Legacy Inspector and Cleaner)",
      rm_2_p: "A separate future project adding built-in quarantine and guided in-app cleaning workflows.",
      footer_copy: "© 2026 IORI SOFT — Released under the MIT License."
    },
    ja: {
      page_title: "Mac Legacy Inspector (MLI) — Apple Silicon Mac の古い Intel アプリ・残骸を安全に棚卸し",
      nav_features: "特徴",
      nav_workflow: "安全設計",
      nav_download: "ダウンロード",
      nav_uninstall: "アンインストール",
      hero_badge: "v1.6.2 • macOS 14.0+ • Apple Silicon • MIT オープンソース",
      hero_h1_1: "Mac に残る古い Intel アプリと",
      hero_h1_2: "残骸ファイルを、安全に可視化。",
      hero_lead: "Mac Legacy Inspector (MLI) は、100% ネイティブ Swift で動く macOS アプリです。Intel 専用バイナリ・常駐設定・KEXT・/usr/local・残骸フォルダを数秒で横断調査し、アプリ内で勝手に削除することなく安全に仕分けできます。",
      btn_download_dmg: "DMG をダウンロード (v1.6.2)",
      btn_github: "GitHub で見る",
      hero_meta_1: "Python / Xcode CLT 不要",
      hero_meta_2: "完全ローカル・オフライン動作",
      hero_meta_3: "SHA-256 チェックサム",
      mock_pill: "Intel専用のみ",
      mock_sb_1: "削除候補",
      mock_sb_2: "削除注意（稼働中）",
      mock_sb_3: "システムレポートのみ",
      mock_footer: "読み取り専用スキャン • 安全ロック付きゴミ箱移動スクリプト (.txt) を出力",
      eyebrow_why: "主な特徴",
      why_title: "Apple Silicon 移行後の棚卸しを、安全かつ徹底的に。",
      why_lead: "Intel Mac からのデータ移行で引き継がれた古い常駐設定や KEXT、Intel 専用アプリを、数秒でまとめて見つけ出します。",
      feat_1_t: "100% ネイティブ Swift 実装",
      feat_1_p: "Mach-O / FAT ヘッダを Swift で直接解析。Python も Xcode Command Line Tools も一切不要で、初期化直後の Mac でもそのまま動きます。",
      feat_2_t: "システムレポートとの突合比較",
      feat_2_p: "MLI の直接スキャン結果と system_profiler (システムレポート) を自動比較。深い階層に隠れた Intel/32bit アプリも見逃しません。",
      feat_3_t: "アプリ内では一切ファイルを変更しない",
      feat_3_p: "スキャンも仕分けも完全な読み取り専用。1クリックで「削除 / 残す」を仕分けし、中身を目視確認できるゴミ箱移動スクリプト (.txt) を書き出します。",
      eyebrow_scan: "8つの調査カテゴリ",
      scan_title: "macOS 全体を横断スキャン。",
      scan_lead: "ps / launchctl / kextstat / systemextensionsctl で稼働・登録状態を確認し、動作中の項目は最優先で「削除注意」として保護します。",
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
      st_8_t: "パッケージ履歴 (pkgutil)",
      st_8_p: "サードパーティ製インストーラの導入履歴を収集し、検出項目と関連付け。",
      eyebrow_wf: "安全第一のワークフロー",
      wf_title: "3ステップ。いつでも元に戻せる安心設計。",
      wf_lead: "いきなりの一括削除はしません。確認からゴミ箱移動まで、すべて自分の目で確かめながら進められます。",
      wf_1_t: "スキャン（読み取り専用）",
      wf_1_p: "数秒で Mac 全体を調査し、「削除注意（稼働中）」「削除候補」「要確認」へ自動分類します。",
      wf_2_t: "1クリックで仕分け",
      wf_2_p: "各行のボタンで「削除 / 残す / 未設定」を切り替え。「残す」を付けた項目は全選択しても保護されます。",
      wf_3_t: "安全なゴミ箱移動スクリプト出力",
      wf_3_p: "先頭に安全ロック (exit 1)、一意なゴミ箱退避フォルダ (mktemp)、元パス・所有者記録 (manifest.txt)、同一ボリューム検査を備えた .txt を出力します。",
      eyebrow_dl: "ダウンロードと初回起動",
      dl_title: "Mac Legacy Inspector v1.6.2 を入手",
      dl_lead: "MIT ライセンスの無料オープンソースソフトウェアです。macOS 14.0 (Sonoma) 以降の Apple Silicon Mac に対応しています。",
      dl_card_1_t: "直接ダウンロード",
      dl_card_1_p: "/Applications へドラッグ＆ドロップで入れられる DMG 版と、すぐ展開できる ZIP 版を用意しています。",
      dl_card_2_t: "初回起動の手順（macOS Gatekeeper）",
      dl_card_2_li1: "現在アドホック署名版のため、初回のみ macOS の警告が出ます。",
      dl_card_2_li2: "/Applications にコピーした Mac Legacy Inspector.app を一度ダブルクリックします。",
      dl_card_2_li3: "「開けません」と表示されたら、システム設定 → プライバシーとセキュリティ を開き、下部の「このまま開く」をクリックします。",
      dl_card_2_li4: "ダウンロードしたファイルの整合性は SHA256SUMS.txt で検証できます。",
      eyebrow_data: "データ保存場所とアンインストール",
      data_title: "保存場所は明確。きれいにアンインストール可能。",
      data_lead: "MLI 自身の設定やログは macOS 標準のユーザー領域だけに保存し、常駐プロセスは一切登録しません。",
      data_card_1_t: "設定・データの保存場所",
      data_li_1: "仕分け結果・キャッシュ・ログ: ~/Library/Application Support/Mac Legacy Inspector/",
      data_li_2: "アプリ設定（言語・ウィンドウ状態）: ~/Library/Preferences/com.iorisoft.mac-legacy-inspector.plist",
      data_li_3: "ウィンドウ復元状態: ~/Library/Saved Application State/com.iorisoft.mac-legacy-inspector.savedState",
      data_card_2_t: "初期化・完全アンインストール",
      data_card_2_p: "MLI を終了した状態でターミナルから実行すると、設定初期化や完全アンインストールができます。",
      code_reset_label: "設定・データのみ初期化（アプリ本体は残す）",
      code_uninstall_label: "完全アンインストール",
      copy_btn: "コピー",
      copied_btn: "コピーしました",
      eyebrow_rm: "ロードマップ",
      rm_title: "役割を分けた 2 つのエディション。",
      rm_1_badge: "公開中 — v1.6.2",
      rm_1_t: "MLI (Mac Legacy Inspector)",
      rm_1_p: "読み取り専用の調査・仕分け・システムレポート比較・ゴミ箱移動スクリプト出力に特化した安全版（本リポジトリ）。",
      rm_2_badge: "開発予定 — v2.0.0〜",
      rm_2_t: "MLIC (Mac Legacy Inspector and Cleaner)",
      rm_2_p: "アプリ本体に隔離・クリーニング機能を搭載する別プロジェクトとして展開予定です。",
      footer_copy: "© 2026 IORI SOFT — MIT ライセンスで公開されています。"
    }
  };

  const MOCK_DATA = {
    delete: [
      { title: "OldScannerUtility.app", sub: "/Applications/OldScannerUtility.app • Intel (x86_64) • 5.4 yrs", badge: "badge-del", labelEn: "Delete", labelJa: "削除" },
      { title: "com.legacy.updater.plist", sub: "~/Library/LaunchAgents/com.legacy.updater.plist • Missing target", badge: "badge-del", labelEn: "Delete", labelJa: "削除" },
      { title: "LegacyDriver.kext", sub: "/Library/Extensions/LegacyDriver.kext • Unloaded • Intel", badge: "badge-del", labelEn: "Delete", labelJa: "削除" }
    ],
    caution: [
      { title: "com.vendor.audio.daemon", sub: "/Library/LaunchDaemons/com.vendor.audio.daemon.plist • Registered", badge: "badge-warn", labelEn: "Caution", labelJa: "削除注意" },
      { title: "HelperTool", sub: "/Library/PrivilegedHelperTools/com.vendor.helper • Running", badge: "badge-warn", labelEn: "Caution", labelJa: "削除注意" },
      { title: "LegacySync.app", sub: "/Applications/LegacySync.app • Active process • Keep", badge: "badge-keep", labelEn: "Keep", labelJa: "残す" }
    ],
    sysrep: [
      { title: "PrinterUtility.app", sub: "/Library/Printers/Vendor/PrinterUtility.app • Intel (x86_64)", badge: "badge-warn", labelEn: "Review", labelJa: "要確認" },
      { title: "LegacyUninstaller.app", sub: "/Library/Application Support/Vendor/Uninstaller.app • Intel", badge: "badge-del", labelEn: "Delete", labelJa: "削除" }
    ]
  };

  let currentLang = "en";
  let currentTab = "delete";

  function detectLang() {
    const saved = localStorage.getItem("mli_web_lang");
    if (saved === "ja" || saved === "en") return saved;
    const nav = (navigator.language || "en").toLowerCase();
    return nav.startsWith("ja") ? "ja" : "en";
  }

  function renderMockRows() {
    const container = document.getElementById("mock-rows");
    if (!container) return;
    const rows = MOCK_DATA[currentTab] || MOCK_DATA.delete;
    container.innerHTML = rows.map(r => `
      <div class="mac-row">
        <div class="row-main">
          <div class="row-title">${r.title}</div>
          <div class="row-sub">${r.sub}</div>
        </div>
        <span class="badge ${r.badge}">${currentLang === "ja" ? r.labelJa : r.labelEn}</span>
      </div>
    `).join("");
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

    renderMockRows();
  }

  document.addEventListener("DOMContentLoaded", () => {
    document.querySelectorAll(".lang-btn").forEach(btn => {
      btn.addEventListener("click", () => applyLang(btn.getAttribute("data-lang")));
    });

    document.querySelectorAll(".sb-item[data-tab]").forEach(btn => {
      btn.addEventListener("click", () => {
        currentTab = btn.getAttribute("data-tab");
        document.querySelectorAll(".sb-item[data-tab]").forEach(b => b.classList.remove("is-active"));
        btn.classList.add("is-active");
        renderMockRows();
      });
    });

    document.querySelectorAll(".copy-btn[data-copy-target]").forEach(btn => {
      btn.addEventListener("click", async () => {
        const target = document.getElementById(btn.getAttribute("data-copy-target"));
        if (!target) return;
        try {
          await navigator.clipboard.writeText(target.textContent.trim());
          const dict = I18N[currentLang];
          btn.textContent = dict.copied_btn;
          setTimeout(() => {
            btn.textContent = I18N[currentLang].copy_btn;
          }, 1800);
        } catch (_) {}
      });
    });

    applyLang(detectLang());
  });
})();
