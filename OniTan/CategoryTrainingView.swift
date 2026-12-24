import SwiftUI

// MARK: - Category Training View

/// Full-screen list of all training categories sourced from categories.json.
/// Falls back to hard-coded entries if the file is absent.
struct CategoryTrainingView: View {
    @EnvironmentObject var themeManager: ThemeManager
    @EnvironmentObject var statsRepo: StudyStatsRepository
    @EnvironmentObject var xpRepo: GamificationRepository
    @EnvironmentObject var masteryRepo: MasteryRepository

    private var categories: [CategoryEntry] {
        categoryManifest?.categories ?? CategoryEntry.fallbacks
    }

    /// Accuracy across all stages belonging to this category, or `nil` if no attempts yet.
    private func accuracy(for entry: CategoryEntry) -> Double? {
        masteryRepo.progress(for: entry, in: allQuestions).accuracy
    }

    private func isUnlocked(_ entry: CategoryEntry) -> Bool {
        guard let requiredLevel = entry.unlockLevel else { return true }
        return xpRepo.level >= requiredLevel
    }

    var body: some View {
        ZStack {
            OniTanTheme.backgroundGradientFallback.ignoresSafeArea()

            ScrollView {
                LazyVStack(spacing: 14) {
                    header

                    // 本番の出題順で並べる（正答率で並びが入れ替わると目的の道場を探しにくいため）
                    ForEach(categories) { entry in
                        if isUnlocked(entry) {
                            let acc = accuracy(for: entry)
                            NavigationLink(destination: TrainingModePickerView(category: entry)) {
                                CategoryRowCard(
                                    entry: entry,
                                    accuracy: acc,
                                    needsReview: acc.map { $0 < entry.targetAccuracy } ?? false,
                                    isLocked: false,
                                    requiredLevel: nil,
                                    progress: masteryRepo.progress(for: entry, in: allQuestions)
                                )
                            }
                            .buttonStyle(OniPressScaleButtonStyle(pressedScale: 0.98, animationDuration: 0.1))
                            .accessibilityLabel("\(entry.title) — \(entry.description)")
                            .accessibilityHint("タップして\(entry.title)のモードを選択")
                        } else {
                            CategoryRowCard(
                                entry: entry,
                                accuracy: nil,
                                needsReview: false,
                                isLocked: true,
                                requiredLevel: entry.unlockLevel
                            )
                            .accessibilityLabel("\(entry.title) — ロック中")
                            .accessibilityHint("Lv.\(entry.unlockLevel ?? 0)で解放されます")
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 16)
                .padding(.bottom, 36)
            }
        }
        .navigationTitle("道場選択")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("分野別に鍛える")
                .font(.system(size: 24, weight: .black, design: .rounded))
                .foregroundColor(OniTanTheme.textPrimary)

            Text("弱点を一つずつ削るための、準1級専用道場。")
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundColor(OniTanTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            Rectangle()
                .fill(OniTanTheme.goldGradient)
                .frame(width: 44, height: 2)
                .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.bottom, 4)
    }
}

// MARK: - Category Row Card

private struct CategoryRowCard: View {
    let entry: CategoryEntry
    let accuracy: Double?
    let needsReview: Bool
    let isLocked: Bool
    let requiredLevel: Int?
    var progress: DojoProgress? = nil

    private var accentColor: Color {
        if isLocked { return OniTanTheme.textTertiary }
        return needsReview ? OniTanTheme.sealRed : OniTanTheme.accentWeak
    }

    private var displayTitle: String {
        entry.title.replacingOccurrences(of: "道場", with: "")
    }

    private var questionCount: Int {
        if !entry.stageIDs.isEmpty {
            let stageSet = Set(entry.stageIDs)
            return quizData.stages
                .filter { stageSet.contains($0.stage) }
                .flatMap(\.questions)
                .filter { $0.kind.isExamEligible }
                .count
        }
        let kindSet = Set(entry.questionKinds)
        return allQuestions.filter { kindSet.contains($0.kind) }.count
    }

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(accentColor.opacity(0.12))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(accentColor.opacity(0.35), lineWidth: 1)
                    )
                    .frame(width: 48, height: 48)

                Image(systemName: isLocked ? "lock.fill" : entry.iconName)
                    .font(.system(size: 20, weight: .bold))
                    .foregroundColor(accentColor)
            }
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 7) {
                Text(displayTitle)
                    .font(.system(size: 17, weight: .black, design: .rounded))
                    .foregroundColor(isLocked ? OniTanTheme.textTertiary : OniTanTheme.textPrimary)

                Text(isLocked ? "Lv.\(requiredLevel ?? 0) で解放されます" : entry.description)
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundColor(isLocked ? OniTanTheme.textTertiary.opacity(0.8) : OniTanTheme.textSecondary)
                    .lineLimit(1)
                    .fixedSize(horizontal: false, vertical: true)

                if isLocked {
                    metadataPill(text: "ロック中")
                } else {
                    HStack(spacing: 10) {
                        metadataPill(text: "\(questionCount) 問")
                        metadataPill(text: "目標 \(Int(entry.targetAccuracy * 100))%")
                        if let accuracy {
                            metadataPill(
                                text: "正答率 \(Int(accuracy * 100))%",
                                color: needsReview ? OniTanTheme.sealRed : OniTanTheme.textTertiary
                            )
                        }
                        if needsReview {
                            Text("要復習")
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                                .foregroundColor(OniTanTheme.sealRed)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(
                                    Capsule()
                                        .fill(OniTanTheme.sealRed.opacity(0.16))
                                        .overlay(Capsule().stroke(OniTanTheme.sealRed.opacity(0.4), lineWidth: 1))
                                )
                        }
                    }

                    if let progress, progress.total > 0 {
                        masteryBar(progress)
                    }
                }
            }

            Spacer(minLength: 8)

            if isLocked {
                Text("ロック")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundColor(OniTanTheme.textTertiary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(
                        Capsule()
                            .fill(OniTanTheme.cardBackgroundPressed)
                            .overlay(Capsule().stroke(OniTanTheme.cardBorder, lineWidth: 1))
                    )
            } else {
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(OniTanTheme.textTertiary)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: OniTanTheme.radiusCard)
                .fill(
                    LinearGradient(
                        colors: [
                            OniTanTheme.cardBackgroundPressed.opacity(0.82),
                            OniTanTheme.cardBackground.opacity(0.92)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: OniTanTheme.radiusCard)
                        .stroke(accentColor.opacity(0.18), lineWidth: 1)
                )
        )
        .opacity(isLocked ? 0.56 : 1)
        .shadow(color: .black.opacity(0.24), radius: 10, y: 5)
    }

    private func masteryBar(_ progress: DojoProgress) -> some View {
        HStack(spacing: 8) {
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.white.opacity(0.08))
                    Capsule()
                        .fill(Color(hex: entry.colorHex).opacity(0.45))
                        .frame(width: proxy.size.width * progress.attemptedRatio)
                    Capsule()
                        .fill(Color(hex: entry.colorHex))
                        .frame(width: proxy.size.width * progress.masteryRatio)
                }
            }
            .frame(height: 4)

            Text("習得 \(progress.mastered)/\(progress.total)")
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .foregroundColor(OniTanTheme.textTertiary)
                .fixedSize()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("全\(progress.total)問中、習得\(progress.mastered)問、挑戦済み\(progress.attempted)問")
    }

    private func metadataPill(text: String, color: Color = OniTanTheme.textTertiary) -> some View {
        Text(text)
            .font(.system(size: 11, weight: .semibold, design: .rounded))
            .foregroundColor(color)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(
                Capsule()
                    .fill(Color.black.opacity(0.18))
                    .overlay(Capsule().stroke(OniTanTheme.cardBorder, lineWidth: 1))
            )
    }
}

// MARK: - Fallback categories (used if categories.json fails to load)

extension CategoryEntry {
    /// Hard-coded fallbacks matching the real Kanken Pre-1 exam structure.
    /// Used when categories.json is absent or fails to load.
    static var fallbacks: [CategoryEntry] {
        [
            CategoryEntry(
                id: "reading",
                title: "読み道場",
                description: "例文中の傍線部の読みを鍛える",
                questionKinds: [.sentenceReading],
                stageIDs: [],
                targetAccuracy: 0.90,
                iconName: "character.book.closed",
                colorHex: "#D8B45A"
            ),
            CategoryEntry(
                id: "commonKanji",
                title: "共通漢字道場",
                description: "複数の語に共通する一字を選ぶ",
                questionKinds: [.commonKanji],
                stageIDs: [],
                targetAccuracy: 0.90,
                iconName: "square.on.square",
                colorHex: "#D8B45A"
            ),
            CategoryEntry(
                id: "errorCorrection",
                title: "誤字訂正道場",
                description: "文中の誤った漢字を見つける",
                questionKinds: [.errorCorrection],
                stageIDs: [],
                targetAccuracy: 0.90,
                iconName: "checkmark.circle",
                colorHex: "#B91C2B"
            ),
            CategoryEntry(
                id: "yojijukugo",
                title: "四字熟語道場",
                description: "四字熟語の意味と欠けた文字を覚える",
                questionKinds: [.yojijukugo],
                stageIDs: [],
                targetAccuracy: 0.90,
                iconName: "square.grid.2x2",
                colorHex: "#D8B45A"
            ),
            CategoryEntry(
                id: "synonym_antonym",
                title: "類義語・対義語道場",
                description: "意味が近い・反対の語を覚える",
                questionKinds: [.synonym, .antonym],
                stageIDs: [],
                targetAccuracy: 0.90,
                iconName: "arrow.left.arrow.right",
                colorHex: "#D8B45A"
            ),
            CategoryEntry(
                id: "proverb",
                title: "故事・ことわざ道場",
                description: "故事成語・ことわざの意味と用法",
                questionKinds: [.proverb],
                stageIDs: [],
                targetAccuracy: 0.90,
                iconName: "quote.bubble",
                colorHex: "#D8B45A"
            ),
            CategoryEntry(
                id: "passage",
                title: "文章題道場",
                description: "文章中の読みや語彙・文脈を問う",
                questionKinds: [.passageReading, .passageVocabulary],
                stageIDs: [],
                targetAccuracy: 0.90,
                iconName: "doc.text.below.ecg",
                colorHex: "#D8B45A"
            ),
        ]
    }
}
