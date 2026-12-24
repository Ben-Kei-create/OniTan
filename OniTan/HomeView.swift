import SwiftUI

// MARK: - Ink Palette
//
// Premium dark "ink & seal" palette for the Home screen.
// Avoids purple/blue; built around near-black ink, deep vermilion red and muted gold.

private enum HomeInk {
    static let background = OniTanTheme.inkBackground
    static let backgroundSecondary = OniTanTheme.inkBackgroundSecondary
    static let cardBackground = OniTanTheme.inkCard
    static let cardBackgroundAlt = OniTanTheme.inkCardPressed
    static let red = OniTanTheme.sealRed
    static let redDark = OniTanTheme.sealRedDark
    static let gold = OniTanTheme.mutedGold
    static let textPrimary = OniTanTheme.washiText
    static let textSecondary = OniTanTheme.washiSecondary
    static let border = OniTanTheme.mutedGold.opacity(0.12)
}

// MARK: - Home View (v2)
//
// v2 の設計方針:
//  1. 開いた瞬間に「今日やること」が一つだけ大きく見える（今日の稽古カード）。
//  2. 合格までの距離を数字で示し、次の一手（苦手な道場）へ直接進める（合格準備度カード）。
//  3. 道場は本番の出題順にタイルで並べ、習得の進み具合を一目で比べられる。
//  4. 模試・漢字一覧などの補助機能は下にまとめ、主役の導線を邪魔しない。

struct HomeView: View {
    @EnvironmentObject var appState: AppState
    @EnvironmentObject var statsRepo: StudyStatsRepository
    @EnvironmentObject var streakRepo: StreakRepository
    @EnvironmentObject var xpRepo: GamificationRepository
    @EnvironmentObject var themeManager: ThemeManager
    @EnvironmentObject var donationManager: DonationManager
    @EnvironmentObject var masteryRepo: MasteryRepository
    @EnvironmentObject var examResultRepo: ExamResultRepository

    static let streakChallengeUnlockLevel = 10

    @State private var freezeToastVisible = false
    @State private var lastShownFreezeID: Int = -1
    @State private var unlockToastMessage: String? = nil
    @State private var unlockToastQueue: [String] = []

    var body: some View {
        VStack(spacing: 0) {
        NavigationStack {
            GeometryReader { proxy in
                let isCompactHeight = proxy.size.height < 700
                let contentWidth = max(0, min(proxy.size.width - (isCompactHeight ? 16 : 20), 560))

                ZStack {
                    inkBackground
                        .ignoresSafeArea()

                    if let loadError = dataLoadError {
                        dataErrorBanner(loadError)
                    }

                    ScrollView {
                        VStack(spacing: 0) {
                            headerSection(isCompact: isCompactHeight)

                            todayCard(isCompact: isCompactHeight)
                                .padding(.top, isCompactHeight ? 12 : 16)

                            readinessCard
                                .padding(.top, 12)

                            dojoSection
                                .padding(.top, isCompactHeight ? 20 : 24)

                            toolsSection
                                .padding(.top, isCompactHeight ? 20 : 24)

                            Color.clear
                                .frame(height: donationManager.hasDonated ? 18 : 28)
                        }
                        .padding(.horizontal, isCompactHeight ? 16 : 20)
                        .padding(.top, isCompactHeight ? 8 : 14)
                        .frame(maxWidth: contentWidth)
                        .frame(maxWidth: .infinity)
                    }
                }
            }
            .navigationBarHidden(true)
            .overlay(alignment: .top) {
                if freezeToastVisible {
                    freezeConsumedToast
                        .padding(.top, 12)
                        .transition(.move(edge: .top).combined(with: .opacity))
                } else if let unlockToastMessage {
                    unlockToast(unlockToastMessage)
                        .padding(.top, 12)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
            }
            .onAppear {
                let current = streakRepo.freezeConsumedNoticeID
                if lastShownFreezeID == -1 {
                    lastShownFreezeID = current
                    if current > 0 { showFreezeToast() }
                }
                showNextUnlockToastIfNeeded()
            }
            .onChange(of: streakRepo.freezeConsumedNoticeID) { newID in
                guard newID != lastShownFreezeID else { return }
                lastShownFreezeID = newID
                showFreezeToast()
            }
            .onChange(of: xpRepo.unlockNotices) { _ in
                showNextUnlockToastIfNeeded()
            }
        }
        .background(inkBackground.ignoresSafeArea())

        if !donationManager.hasDonated {
            AdBannerView()
                .padding(.top, 10)
                .padding(.bottom, 8)
                .frame(maxWidth: .infinity)
                .background(
                    VStack(spacing: 0) {
                        Rectangle()
                            .fill(HomeInk.border)
                            .frame(height: 1)
                        HomeInk.background
                    }
                )
        }
        } // VStack
    }

    // MARK: - Background

    private var inkBackground: some View {
        LinearGradient(
            colors: [HomeInk.background, HomeInk.backgroundSecondary],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    // MARK: - Toasts

    private var freezeConsumedToast: some View {
        HStack(spacing: 8) {
            Image(systemName: "snowflake")
                .foregroundColor(HomeInk.red)
            Text("ストリーク保護を使って継続しました")
                .font(.system(.caption, design: .rounded))
                .foregroundColor(HomeInk.textPrimary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            Capsule()
                .fill(Color.black.opacity(0.45))
                .overlay(Capsule().stroke(HomeInk.border, lineWidth: 1))
        )
        .accessibilityLabel("ストリーク保護を使用しました")
    }

    private func showFreezeToast() {
        withAnimation(.easeInOut(duration: 0.2)) {
            freezeToastVisible = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            withAnimation(.easeInOut(duration: 0.2)) {
                freezeToastVisible = false
            }
        }
    }

    private func unlockToast(_ message: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "lock.open.fill")
                .foregroundColor(HomeInk.gold)
            Text(message)
                .font(.system(.caption, design: .rounded))
                .foregroundColor(HomeInk.textPrimary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            Capsule()
                .fill(Color.black.opacity(0.45))
                .overlay(Capsule().stroke(HomeInk.border, lineWidth: 1))
        )
        .accessibilityLabel(message)
    }

    private func showNextUnlockToastIfNeeded() {
        if !xpRepo.unlockNotices.isEmpty {
            unlockToastQueue.append(contentsOf: xpRepo.unlockNotices)
            xpRepo.clearUnlockNotices()
        }

        guard unlockToastMessage == nil, !freezeToastVisible, !unlockToastQueue.isEmpty else { return }

        let next = unlockToastQueue.removeFirst()
        withAnimation(.easeInOut(duration: 0.2)) {
            unlockToastMessage = next
        }
        OniTanTheme.hapticSuccess()
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) {
            withAnimation(.easeInOut(duration: 0.2)) {
                unlockToastMessage = nil
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                showNextUnlockToastIfNeeded()
            }
        }
    }

    // MARK: - Header

    private func headerSection(isCompact: Bool) -> some View {
        let state = xpRepo.levelState(for: xpRepo.totalXP)
        let markSize: CGFloat = isCompact ? 38 : 42

        return HStack(alignment: .center, spacing: 10) {
            OniOptionalArtwork(
                assetName: OniArtworkAsset.headerMark,
                width: markSize,
                height: markSize
            ) {
                Text("鬼")
                    .font(.system(size: isCompact ? 22 : 24, weight: .black, design: .serif))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [HomeInk.gold, HomeInk.red],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: markSize, height: markSize)
                    .background(
                        Circle()
                            .fill(HomeInk.cardBackground)
                            .overlay(Circle().stroke(HomeInk.gold.opacity(0.25), lineWidth: 1))
                    )
            }
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 1) {
                Text("鬼単")
                    .font(.system(size: isCompact ? 22 : 26, weight: .black, design: .rounded))
                    .foregroundColor(HomeInk.textPrimary)
                    .accessibilityLabel("鬼単アプリ")

                Text("漢字検定準1級 対策")
                    .font(.system(size: isCompact ? 11 : 12, weight: .regular, design: .rounded))
                    .foregroundColor(HomeInk.textSecondary)
                    .accessibilityHidden(true)
            }

            Spacer()

            HomeLevelChip(level: state.level, progress: state.progress)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("レベル\(state.level)、次のレベルまで\(max(0, state.xpToNext - state.xpInLevel))経験値")

            HomeHeaderIconButton(
                icon: "gearshape.fill",
                accessibilityTitle: "設定",
                compact: isCompact,
                destination: SettingsView()
            )
        }
    }

    // MARK: - Today Card

    private var todayStage: Stage {
        TodaySessionBuilder.buildTodayStage(
            allStages: quizData.stages,
            statsRepo: statsRepo,
            clearedStages: appState.clearedStages
        )
    }

    private var weakReviewStage: Stage {
        WeakPointSessionBuilder.buildWeakStage(
            statsRepo: statsRepo,
            allStages: quizData.stages
        )
    }

    private func todayDetailText(done: Int, remaining: Int, completed: Bool) -> String {
        if completed { return "この調子。もう10問で記憶を固めよう" }
        if done == 0 { return "まずは10問。5分ほどで終わります" }
        return "あと\(remaining)問正解で今日の目標達成"
    }

    private func todayCard(isCompact: Bool) -> some View {
        let goal = StreakRepository.dailyGoalQuestions
        let done = min(streakRepo.todayAnswerCount, goal)
        let remaining = max(0, goal - streakRepo.todayAnswerCount)
        let completed = streakRepo.todayCompleted
        let canStart = !quizData.stages.isEmpty
        let ringSize: CGFloat = isCompact ? 62 : 70

        return VStack(alignment: .leading, spacing: isCompact ? 12 : 14) {
            HStack(alignment: .center, spacing: 14) {
                ZStack {
                    ProgressRingView(
                        progress: Double(done) / Double(max(goal, 1)),
                        lineWidth: 7,
                        size: ringSize,
                        gradient: Gradient(colors: [HomeInk.gold, HomeInk.textPrimary]),
                        label: ""
                    )
                    VStack(spacing: -2) {
                        Text("\(done)")
                            .font(.system(size: isCompact ? 22 : 24, weight: .black, design: .rounded))
                            .foregroundColor(HomeInk.textPrimary)
                        Text("/\(goal)")
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .foregroundColor(HomeInk.textPrimary.opacity(0.7))
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("今日の正解数 \(done)問、目標\(goal)問")

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(completed ? "今日の目標を達成" : "今日の稽古")
                            .font(.system(size: isCompact ? 19 : 21, weight: .black, design: .rounded))
                            .foregroundColor(HomeInk.textPrimary)
                        if completed {
                            Image(systemName: "checkmark.seal.fill")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(HomeInk.gold)
                                .accessibilityHidden(true)
                        }
                    }

                    Text(todayDetailText(done: done, remaining: remaining, completed: completed))
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundColor(HomeInk.textPrimary.opacity(0.82))
                        .fixedSize(horizontal: false, vertical: true)

                    HStack(spacing: 5) {
                        Image(systemName: "flame.fill")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(HomeInk.gold)
                            .accessibilityHidden(true)
                        Text(streakRepo.currentStreak > 0 ? "\(streakRepo.currentStreak)日連続" : "連続記録はここから")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundColor(HomeInk.textPrimary.opacity(0.9))
                        if streakRepo.longestStreak > 0 {
                            Text("・最長 \(streakRepo.longestStreak)日")
                                .font(.system(size: 11, weight: .medium, design: .rounded))
                                .foregroundColor(HomeInk.textPrimary.opacity(0.65))
                        }
                    }
                }

                Spacer(minLength: 0)
            }

            StreakCalendarStrip(streakRepo: streakRepo)

            if canStart {
                NavigationLink(
                    destination: MainView(
                        stage: todayStage,
                        appState: appState,
                        statsRepo: statsRepo,
                        streakRepo: streakRepo,
                        xpRepo: xpRepo,
                        masteryRepo: masteryRepo,
                        mode: .quick10,
                        clearTitle: "今日の10問 完了！"
                    )
                ) {
                    HStack(spacing: 8) {
                        Image(systemName: completed ? "arrow.clockwise" : "play.fill")
                            .font(.system(size: 14, weight: .black))
                        Text(completed ? "もう10問解く" : "10問はじめる")
                            .font(.system(size: 16, weight: .black, design: .rounded))
                    }
                    .foregroundColor(HomeInk.redDark)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, isCompact ? 12 : 14)
                    .background(
                        RoundedRectangle(cornerRadius: 14)
                            .fill(HomeInk.textPrimary)
                    )
                }
                .buttonStyle(OniPressScaleButtonStyle(pressedScale: 0.97))
                .accessibilityIdentifier("home_today_card")
                .accessibilityHint("弱点と新しい問題をまぜた10問を始めます")
            } else {
                Text("問題データを読み込めませんでした")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundColor(HomeInk.textPrimary.opacity(0.7))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .accessibilityIdentifier("home_today_card")
            }
        }
        .padding(isCompact ? 16 : 18)
        .background(
            ZStack(alignment: .topTrailing) {
                LinearGradient(
                    colors: [HomeInk.red, HomeInk.redDark],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                OniOptionalArtwork(
                    assetName: OniArtworkAsset.todayCard,
                    width: 132,
                    height: 132
                ) {
                    Text("鬼")
                        .font(.system(size: 120, weight: .black, design: .serif))
                        .foregroundColor(Color.black.opacity(0.10))
                }
                .opacity(0.28)
                .offset(x: 22, y: -22)
                .accessibilityHidden(true)
            }
        )
        .clipShape(RoundedRectangle(cornerRadius: 22))
        .overlay(
            RoundedRectangle(cornerRadius: 22)
                .stroke(HomeInk.textPrimary.opacity(0.10), lineWidth: 1)
        )
        .shadow(color: HomeInk.red.opacity(0.35), radius: 18, y: 8)
    }

    // MARK: - Readiness Card

    private var readiness: ReadinessScore {
        ReadinessCalculator.calculate(
            masteryRepo: masteryRepo,
            allQuestions: allQuestions,
            examResultRepo: examResultRepo
        )
    }

    private var categories: [CategoryEntry] {
        categoryManifest?.categories ?? CategoryEntry.fallbacks
    }

    private func isUnlocked(_ entry: CategoryEntry) -> Bool {
        guard let requiredLevel = entry.unlockLevel else { return true }
        return xpRepo.level >= requiredLevel
    }

    /// 苦手な分野の道場（解放済みのもの）。
    private func weakestCategory(in score: ReadinessScore) -> CategoryEntry? {
        for kind in score.weakestKinds {
            if let entry = categories.first(where: { $0.questionKinds.contains(kind) }), isUnlocked(entry) {
                return entry
            }
        }
        return nil
    }

    private var readinessCard: some View {
        let score = readiness
        let hasStarted = score.byKind.values.contains { $0 > 0 }
        let weakest: CategoryEntry? = hasStarted ? weakestCategory(in: score) : nil

        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 14) {
                ProgressRingView(
                    progress: score.overall,
                    lineWidth: 6,
                    size: 56,
                    gradient: Gradient(colors: [HomeInk.red, HomeInk.gold]),
                    label: hasStarted ? "\(score.overallPercent)%" : "–"
                )

                VStack(alignment: .leading, spacing: 3) {
                    Text("合格準備度")
                        .font(.system(size: 15, weight: .black, design: .rounded))
                        .foregroundColor(HomeInk.textPrimary)

                    Text(hasStarted ? score.recommendation : "解くほど、合格までの距離が見えてきます。")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundColor(HomeInk.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)

                    if hasStarted {
                        Text("予想正答率 \(score.estimatedScorePercent)%（合格の目安 80%）")
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundColor(HomeInk.gold)
                    }
                }

                Spacer(minLength: 0)
            }

            if let weakest {
                NavigationLink(destination: TrainingModePickerView(category: weakest)) {
                    HStack(spacing: 8) {
                        Image(systemName: weakest.iconName)
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(Color(hex: weakest.colorHex))
                        Text("いちばんの伸びしろ：\(weakest.title)")
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .foregroundColor(HomeInk.textPrimary)
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(HomeInk.textSecondary)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(
                        RoundedRectangle(cornerRadius: 12)
                            .fill(Color.black.opacity(0.22))
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .stroke(Color(hex: weakest.colorHex).opacity(0.35), lineWidth: 1)
                            )
                    )
                }
                .buttonStyle(OniPressScaleButtonStyle(pressedScale: 0.98))
                .accessibilityHint("苦手な分野の道場を開きます")
            }
        }
        .padding(16)
        .oniGlassCard()
    }

    // MARK: - Dojo Section

    private var dojoSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HomeSectionTitle(title: "道場", subtitle: "本番の出題順") {
                NavigationLink(destination: CategoryTrainingView()) {
                    HStack(spacing: 3) {
                        Text("一覧")
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10, weight: .bold))
                    }
                    .foregroundColor(HomeInk.gold)
                }
                .accessibilityLabel("道場の一覧を開く")
            }

            LazyVGrid(
                columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)],
                spacing: 10
            ) {
                ForEach(categories) { entry in
                    dojoTile(for: entry)
                }
            }
        }
    }

    @ViewBuilder
    private func dojoTile(for entry: CategoryEntry) -> some View {
        let progress = masteryRepo.progress(for: entry, in: allQuestions)
        if isUnlocked(entry) {
            NavigationLink(destination: TrainingModePickerView(category: entry)) {
                HomeDojoTile(entry: entry, progress: progress, isLocked: false)
            }
            .buttonStyle(OniPressScaleButtonStyle(pressedScale: 0.97))
        } else {
            HomeDojoTile(entry: entry, progress: progress, isLocked: true)
        }
    }

    // MARK: - Tools Section

    private var toolsSection: some View {
        let weakStage = weakReviewStage
        let streakUnlocked = xpRepo.level >= Self.streakChallengeUnlockLevel

        return VStack(alignment: .leading, spacing: 10) {
            HomeSectionTitle(title: "ほかの稽古", subtitle: nil) { EmptyView() }

            VStack(spacing: 0) {
                if !weakStage.questions.isEmpty {
                    HomeToolRow(
                        icon: "exclamationmark.triangle.fill",
                        tint: HomeInk.red,
                        title: "弱点復習",
                        subtitle: "間違えた問題だけをもう一度",
                        badge: "\(weakStage.questions.count)問",
                        destination: AnyView(
                            MainView(
                                stage: weakStage,
                                appState: appState,
                                statsRepo: statsRepo,
                                streakRepo: streakRepo,
                                xpRepo: xpRepo,
                                masteryRepo: masteryRepo,
                                mode: .quick10,
                                clearTitle: "弱点復習 完了！",
                                sessionTitle: "弱点復習"
                            )
                        )
                    )
                    HomeRowDivider()
                }

                HomeToolRow(
                    icon: "doc.text.fill",
                    tint: HomeInk.gold,
                    title: "総合模試",
                    subtitle: "本番と同じ配分で実力を確認",
                    badge: nil,
                    destination: AnyView(ExamRoundSelectionView())
                )
                HomeRowDivider()

                HomeToolRow(
                    icon: "books.vertical.fill",
                    tint: HomeInk.textSecondary,
                    title: "漢字一覧",
                    subtitle: "準1級の漢字を調べる",
                    badge: nil,
                    destination: AnyView(KanjiCatalogView())
                )
                HomeRowDivider()

                HomeToolRow(
                    icon: streakUnlocked ? "bolt.fill" : "lock.fill",
                    tint: streakUnlocked ? HomeInk.gold : HomeInk.textSecondary,
                    title: "連続鬼たん",
                    subtitle: streakUnlocked
                        ? "1問8秒・ミスで終了のタイムアタック"
                        : "Lv.\(Self.streakChallengeUnlockLevel) で解放されます",
                    badge: nil,
                    destination: streakUnlocked ? AnyView(StreakChallengeView(xpRepo: xpRepo)) : nil
                )
            }
            .oniGlassCard()
        }
    }

    // MARK: - Error Banner

    private func dataErrorBanner(_ error: DataLoadError) -> some View {
        VStack {
            HStack(spacing: 8) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.caption.bold())
                    .foregroundColor(HomeInk.gold)
                    .accessibilityHidden(true)
                Text(error.localizedDescription)
                    .font(.caption)
                    .foregroundColor(HomeInk.textPrimary)
                    .lineLimit(2)
            }
            .padding(12)
            .background(Color.red.opacity(0.8))
            .cornerRadius(10)
            .padding(.horizontal)

            Spacer()
        }
        .padding(.top, 8)
        .zIndex(1)
    }
}

// MARK: - Header Icon Button

private struct HomeHeaderIconButton<Destination: View>: View {
    let icon: String
    let accessibilityTitle: String
    let compact: Bool
    let destination: Destination

    var body: some View {
        NavigationLink(destination: destination) {
            Image(systemName: icon)
                .font(.system(size: compact ? 15 : 16, weight: .bold))
                .foregroundColor(HomeInk.textPrimary)
                .frame(width: compact ? 36 : 38, height: compact ? 36 : 38)
                .background(
                    Circle()
                        .fill(HomeInk.cardBackground)
                        .overlay(
                            Circle()
                                .stroke(HomeInk.border, lineWidth: 1)
                        )
                )
        }
        .buttonStyle(OniPressScaleButtonStyle(pressedScale: 0.95))
        .accessibilityLabel(accessibilityTitle)
        .accessibilityHint("タップして\(accessibilityTitle)へ進む")
        .accessibilityIdentifier("home_header_icon_\(accessibilityTitle)")
    }
}

// MARK: - Level Chip

private struct HomeLevelChip: View {
    let level: Int
    let progress: Double

    var body: some View {
        HStack(spacing: 6) {
            Text("Lv.\(level)")
                .font(.system(size: 12, weight: .black, design: .rounded))
                .foregroundColor(HomeInk.background)
                .padding(.horizontal, 7)
                .padding(.vertical, 2)
                .background(Capsule().fill(HomeInk.gold))

            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(HomeInk.border)
                    Capsule()
                        .fill(HomeInk.gold)
                        .frame(width: max(0, min(proxy.size.width, proxy.size.width * progress)))
                }
            }
            .frame(width: 34, height: 4)
        }
        .padding(.leading, 4)
        .padding(.trailing, 8)
        .padding(.vertical, 5)
        .background(
            Capsule()
                .fill(HomeInk.cardBackground)
                .overlay(Capsule().stroke(HomeInk.border, lineWidth: 1))
        )
    }
}

// MARK: - Section Title

private struct HomeSectionTitle<Trailing: View>: View {
    let title: String
    let subtitle: String?
    let trailing: Trailing

    init(title: String, subtitle: String?, @ViewBuilder trailing: () -> Trailing) {
        self.title = title
        self.subtitle = subtitle
        self.trailing = trailing()
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(title)
                .font(.system(size: 17, weight: .black, design: .rounded))
                .foregroundColor(HomeInk.textPrimary)
            if let subtitle {
                Text(subtitle)
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundColor(HomeInk.textSecondary)
            }
            Spacer()
            trailing
        }
        .padding(.horizontal, 2)
    }
}

// MARK: - Dojo Tile

private struct HomeDojoTile: View {
    let entry: CategoryEntry
    let progress: DojoProgress
    let isLocked: Bool

    private var accent: Color {
        isLocked ? HomeInk.textSecondary : Color(hex: entry.colorHex)
    }

    private var shortTitle: String {
        entry.title.replacingOccurrences(of: "道場", with: "")
    }

    private var statusText: String {
        if isLocked { return "Lv.\(entry.unlockLevel ?? 0) で解放" }
        if progress.attempted == 0 { return "\(progress.total)問・未挑戦" }
        if let accuracy = progress.accuracy {
            return "正答率 \(Int((accuracy * 100).rounded()))%"
        }
        return "\(progress.total)問"
    }

    private var isComplete: Bool {
        !isLocked && progress.total > 0 && progress.mastered == progress.total
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: isLocked ? "lock.fill" : entry.iconName)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(accent)
                    .frame(width: 28, height: 28)
                    .background(
                        RoundedRectangle(cornerRadius: 8)
                            .fill(accent.opacity(0.14))
                    )
                    .accessibilityHidden(true)

                Spacer(minLength: 0)

                if isComplete {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(HomeInk.gold)
                        .accessibilityHidden(true)
                }
            }

            Text(shortTitle)
                .font(.system(size: 14, weight: .black, design: .rounded))
                .foregroundColor(isLocked ? HomeInk.textSecondary : HomeInk.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)

            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.07))
                    Capsule()
                        .fill(accent.opacity(0.40))
                        .frame(width: proxy.size.width * progress.attemptedRatio)
                    Capsule()
                        .fill(accent)
                        .frame(width: proxy.size.width * progress.masteryRatio)
                }
            }
            .frame(height: 4)

            Text(statusText)
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .foregroundColor(HomeInk.textSecondary)
                .lineLimit(1)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(HomeInk.cardBackground)
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(accent.opacity(isLocked ? 0.10 : 0.22), lineWidth: 1)
                )
        )
        .opacity(isLocked ? 0.6 : 1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(entry.title)、\(statusText)、習得\(progress.mastered)問、全\(progress.total)問")
        .accessibilityHint(isLocked ? "" : "タップして\(entry.title)を開く")
    }
}

// MARK: - Tool Row

private struct HomeToolRow: View {
    let icon: String
    let tint: Color
    let title: String
    let subtitle: String
    let badge: String?
    let destination: AnyView?

    var body: some View {
        Group {
            if let destination {
                NavigationLink(destination: destination) { content }
                    .buttonStyle(OniPressScaleButtonStyle(pressedScale: 0.99))
            } else {
                content
                    .opacity(0.6)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title) \(subtitle)")
        .accessibilityHint(destination != nil ? "タップして\(title)を開く" : "")
    }

    private var content: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(tint)
                .frame(width: 30)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundColor(HomeInk.textPrimary)
                Text(subtitle)
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundColor(HomeInk.textSecondary)
            }

            Spacer()

            if let badge {
                Text(badge)
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundColor(HomeInk.red)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(HomeInk.red.opacity(0.16)))
            }

            if destination != nil {
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(HomeInk.textSecondary)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 13)
        .contentShape(Rectangle())
    }
}

private struct HomeRowDivider: View {
    var body: some View {
        Rectangle()
            .fill(HomeInk.border)
            .frame(height: 1)
            .padding(.leading, 56)
    }
}
