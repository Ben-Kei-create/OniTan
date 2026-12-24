import Foundation

// MARK: - DojoProgress

/// 分野（道場）ごとの進み具合。今の問題データに含まれる問題だけで数える。
/// （問題を入れ替えた後も、古い問題の記録が数字に混ざらないようにするため）
struct DojoProgress: Equatable {
    let total: Int
    let attempted: Int
    let mastered: Int
    let correct: Int
    let answered: Int

    static let empty = DojoProgress(total: 0, attempted: 0, mastered: 0, correct: 0, answered: 0)

    /// 回答した問題の正答率。まだ一度も解いていなければ nil。
    var accuracy: Double? {
        guard answered > 0 else { return nil }
        return Double(correct) / Double(answered)
    }

    /// 習得済み（3回連続正解かつ正答率90%以上）の割合。
    var masteryRatio: Double {
        guard total > 0 else { return 0 }
        return Double(mastered) / Double(total)
    }

    /// 一度でも解いた問題の割合。
    var attemptedRatio: Double {
        guard total > 0 else { return 0 }
        return Double(attempted) / Double(total)
    }
}

extension MasteryRepository {

    /// 指定した種類の問題について、pool に含まれるものだけで進み具合を集計する。
    func progress(for kinds: Set<QuestionKind>, in pool: [Question]) -> DojoProgress {
        var seen = Set<String>()
        var total = 0
        var attempted = 0
        var mastered = 0
        var correct = 0
        var answered = 0

        for question in pool where kinds.contains(question.kind) {
            guard seen.insert(question.id).inserted else { continue }
            total += 1
            guard let record = records[question.id], record.attempts > 0 else { continue }
            attempted += 1
            answered += record.attempts
            correct += record.correct
            if record.masteryLevel == .mastered {
                mastered += 1
            }
        }

        return DojoProgress(
            total: total,
            attempted: attempted,
            mastered: mastered,
            correct: correct,
            answered: answered
        )
    }

    /// 道場（カテゴリ）単位の進み具合。
    func progress(for entry: CategoryEntry, in pool: [Question]) -> DojoProgress {
        progress(for: Set(entry.questionKinds), in: pool)
    }
}
