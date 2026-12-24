#!/usr/bin/env python3
"""準1級の問題データを Content/jun1/*.tsv から生成する。

使い方:
    python3 Scripts/build_jun1_content.py          # 生成して検証
    python3 Scripts/build_jun1_content.py --check  # 生成せず検証だけ

原稿は Content/jun1/ の TSV（区切りは「|」、# で始まる行はコメント）。
1行＝1問。列の意味は各ファイル先頭のコメント行を参照。
生成物は OniTan/Resources/<kind>_stageN.json と <kind>_stages.json。
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "Content" / "jun1"
RES = ROOT / "OniTan" / "Resources"

# kind -> (tsv, file prefix, stage id base, stage title, stage size)
KINDS = {
    "sentenceReading":    ("reading.tsv",          "reading",              1,   "読み",           20),
    "yojijukugo":         ("yojijukugo.tsv",       "yojijukugo",           101, "四字熟語",       15),
    "synonym":            ("synonym.tsv",          "synonym",              201, "類義語",         15),
    "antonym":            ("antonym.tsv",          "antonym",              301, "対義語",         15),
    "writing":            ("writing.tsv",          "writing",              401, "書き取り",       15),
    "errorCorrection":    ("error_correction.tsv", "error_correction",     501, "誤字訂正",       16),
    "proverb":            ("proverb.tsv",          "proverb",              601, "故事・ことわざ", 15),
    "commonKanji":        ("common_kanji.tsv",     "common_kanji",         701, "共通漢字",       15),
    "hyogaiReading":      ("hyogai.tsv",           "hyogai_reading",       801, "表外の読み",     18),
    "compoundReadingKun": ("compound_kun.tsv",     "compound_reading_kun", 901, "熟語の一字訓",   16),
}

# 本番に出していた見本データ（docs/SUPPLEMENTAL_DATA_STATUS.md 参照）。v2 で廃止。
SAMPLE_FILES = [
    "yojijukugo_questions.json", "synonym_questions.json", "antonym_questions.json",
    "writing_questions.json", "hyogai_reading_questions.json",
    "compound_reading_kun_questions.json", "common_kanji_questions.json",
    "error_correction_questions.json", "proverb_questions.json", "passage_questions.json",
]

errors: list[str] = []


def err(msg: str) -> None:
    errors.append(msg)


def rows(name: str):
    path = SRC / name
    for lineno, raw in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        cols = [c.strip() for c in line.split("|")]
        yield f"{name}:{lineno}", cols


def need(where: str, cols: list[str], n: int) -> bool:
    if len(cols) < n:
        err(f"{where}: 列が足りません（{len(cols)}/{n}）")
        return False
    return True


def diff(cols: list[str], idx: int) -> int:
    try:
        return max(1, min(5, int(cols[idx])))
    except (IndexError, ValueError):
        return 4


def check_choices(where: str, answer: str, wrongs: list[str]) -> list[str]:
    choices = [answer] + wrongs
    if any(not c for c in choices):
        err(f"{where}: 空の選択肢があります")
    if len(set(choices)) != len(choices):
        err(f"{where}: 選択肢が重複しています {choices}")
    return choices


def build_reading(where, c, kind):
    if not need(where, c, 7):
        return None
    target, sentence, ans, w1, w2, w3, meaning = c[:7]
    if target not in sentence:
        err(f"{where}: 例文に対象語「{target}」がありません")
    choices = check_choices(where, ans, [w1, w2, w3])
    label = "表外の読み" if kind == "hyogaiReading" else "読み"
    payload = {"type": kind, "targetKanji": target, "sentenceContext": sentence}
    if kind == "hyogaiReading":
        payload["readingType"] = "hyogai"
    return {
        "kanji": target, "choices": choices, "answer": ans,
        "explain": f"例文: {sentence}\n正解の読み: {ans}\n意味: {meaning}",
        "kind": kind, "tags": [label], "difficulty": diff(c, 7), "payload": payload,
    }


def build_compound(where, c, kind):
    if not need(where, c, 8):
        return None
    comp, ch, ans, w1, w2, w3, comp_read, meaning = c[:8]
    if ch not in comp:
        err(f"{where}: 熟語「{comp}」に「{ch}」がありません")
    choices = check_choices(where, ans, [w1, w2, w3])
    return {
        "kanji": comp, "choices": choices, "answer": ans,
        "explain": f"「{comp}」（{comp_read}）の「{ch}」は「{ans}」と訓読みする。\n意味: {meaning}\n正解の読み: {ans}",
        "kind": kind, "tags": ["熟語の読み・一字訓"], "difficulty": diff(c, 8),
        "payload": {"type": kind, "targetCompound": comp, "targetKanjiInCompound": ch},
    }


def build_yoji(where, c, kind):
    if not need(where, c, 7):
        return None
    yoji, idx_s, w1, w2, w3, reading, meaning = c[:7]
    if len(yoji) != 4:
        err(f"{where}: 四字熟語「{yoji}」が4文字ではありません")
        return None
    idx = int(idx_s)
    ans = yoji[idx]
    blank = yoji[:idx] + "□" + yoji[idx + 1:]
    choices = check_choices(where, ans, [w1, w2, w3])
    return {
        "kanji": yoji, "choices": choices, "answer": ans,
        "explain": f"意味: {meaning}\n正解: {yoji}（{reading}）",
        "kind": kind, "tags": ["四字熟語"], "difficulty": diff(c, 7),
        "payload": {"type": kind, "yoji": blank, "missingIndex": idx, "meaning": meaning},
    }


def build_relation(where, c, kind):
    if not need(where, c, 6):
        return None
    word, ans, w1, w2, w3, note = c[:6]
    choices = check_choices(where, ans, [w1, w2, w3])
    label = "類義語" if kind == "synonym" else "対義語"
    return {
        "kanji": word, "choices": choices, "answer": ans,
        "explain": f"正解: {ans}\n{note}",
        "kind": kind, "tags": [label], "difficulty": diff(c, 6),
        "payload": {"type": kind, "targetWord": word, "relationWord": ans},
    }


def build_proverb(where, c, kind):
    if not need(where, c, 6):
        return None
    text, ans, w1, w2, w3, note = c[:6]
    choices = check_choices(where, ans, [w1, w2, w3])
    return {
        "kanji": text, "choices": choices, "answer": ans,
        "explain": f"意味: {ans}\n{note}",
        "kind": kind, "tags": ["故事・ことわざ"], "difficulty": diff(c, 6),
        "payload": {"type": kind, "proverbText": text, "proverbMeaning": ans},
    }


def build_common(where, c, kind):
    if not need(where, c, 6):
        return None
    terms_s, ans, w1, w2, w3, note = c[:6]
    terms = terms_s.split("・")
    for t in terms:
        if t.count("□") != 1:
            err(f"{where}: 「{t}」に□が1つではありません")
    choices = check_choices(where, ans, [w1, w2, w3])
    return {
        "kanji": terms_s, "choices": choices, "answer": ans,
        "explain": f"正解: {ans}\n{note}",
        "kind": kind, "tags": ["共通漢字"], "difficulty": diff(c, 6),
        "payload": {"type": kind, "blankTerms": terms},
    }


def build_error(where, c, kind):
    if not need(where, c, 7):
        return None
    sentence, wrong, right, w1, w2, w3, note = c[:7]
    if sentence.count(wrong) != 1:
        err(f"{where}: 誤字「{wrong}」が文中にちょうど1回ありません")
    corrected = sentence.replace(wrong, right)
    raw_choices = check_choices(where, right, [w1, w2, w3])
    choices = [f"{wrong}→{x}" for x in raw_choices]
    return {
        "kanji": sentence, "choices": choices, "answer": choices[0],
        "explain": f"「{wrong}」は誤り。正しくは「{right}」。\n{note}\n正しい文: {corrected}",
        "kind": kind, "tags": ["誤字訂正"], "difficulty": diff(c, 7),
        "payload": {"type": kind, "originalSentence": sentence, "correctedSentence": corrected,
                    "wrongKanji": wrong, "correctKanji": right},
    }


def build_writing(where, c, kind):
    if not need(where, c, 6):
        return None
    kana, ans, w1, w2, w3, meaning = c[:6]
    choices = check_choices(where, ans, [w1, w2, w3])
    return {
        "kanji": ans, "prompt": kana, "choices": choices, "answer": ans,
        "explain": f"意味: {meaning}\n正解: {ans}（{kana}）",
        "kind": kind, "tags": ["書き取り"], "difficulty": diff(c, 6),
        "payload": {"type": kind, "kana": kana, "kanaPrompt": kana, "targetKanji": ans, "meaning": meaning},
    }


BUILDERS = {
    "sentenceReading": build_reading, "hyogaiReading": build_reading,
    "compoundReadingKun": build_compound, "yojijukugo": build_yoji,
    "synonym": build_relation, "antonym": build_relation, "proverb": build_proverb,
    "commonKanji": build_common, "errorCorrection": build_error, "writing": build_writing,
}


def chunk(items, size):
    """size ごとに区切る。端数が小さすぎるときは前のステージに混ぜる。"""
    out = [items[i:i + size] for i in range(0, len(items), size)]
    if len(out) > 1 and len(out[-1]) < size // 2:
        out[-2].extend(out.pop())
    return out


def build_all():
    generated: dict[str, list[dict]] = {}
    seen_global: dict[tuple[str, str], str] = {}
    for kind, (tsv, prefix, base, title, size) in KINDS.items():
        qs = []
        keys = set()
        for where, cols in rows(tsv):
            q = BUILDERS[kind](where, cols, kind)
            if q is None:
                continue
            if q["kanji"] in keys:
                err(f"{where}: 同じ分野に「{q['kanji']}」が重複しています")
            keys.add(q["kanji"])
            gk = (kind, q["kanji"])
            seen_global[gk] = where
            qs.append(q)
        generated[kind] = qs
    return generated


def stage_files(kind, qs):
    tsv, prefix, base, title, size = KINDS[kind]
    stages = chunk(qs, size)
    files = {}
    manifest = []
    for n, sq in enumerate(stages, 1):
        sid = base + n - 1
        fname = f"{prefix}_stage{n}.json"
        files[fname] = {"stage": sid, "questions": sq}
        avg = round(sum(q["difficulty"] for q in sq) / len(sq))
        manifest.append({"id": sid, "file": fname, "title": f"{title} {n}", "difficulty": avg})
    files[f"{prefix}_stages.json"] = {"stages": manifest}
    return files


def dump(path: Path, obj) -> None:
    path.write_text(json.dumps(obj, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--check", action="store_true", help="検証のみ（ファイルを書かない）")
    args = ap.parse_args()

    generated = build_all()
    if errors:
        print("エラー:")
        for e in errors:
            print("  -", e)
        return 1

    total = 0
    for kind, qs in generated.items():
        prefix = KINDS[kind][1]
        files = stage_files(kind, qs)
        total += len(qs)
        print(f"{kind:20s} {len(qs):4d}問  {len(files) - 1}ステージ")
        if args.check:
            continue
        # 古いステージファイルを消してから書き出す
        for old in RES.glob(f"{prefix}_stage*.json"):
            if old.name != f"{prefix}_stages.json":
                old.unlink()
        for fname, obj in files.items():
            dump(RES / fname, obj)

    if not args.check:
        for name in SAMPLE_FILES:
            p = RES / name
            if p.exists():
                p.unlink()
    print(f"合計 {total}問")
    return 0


if __name__ == "__main__":
    sys.exit(main())
