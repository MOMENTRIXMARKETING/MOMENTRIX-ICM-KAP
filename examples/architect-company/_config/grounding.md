# Rule Book - Grounding

Binds: anything written into `wiki/`. This rule book is not a skill and not documentation. It binds.

## The invariant

Every load-bearing fact in a wiki article, meaning every number, every date and every quote, exists word for word in a `raw/` file that the article links to.

## The rules

1. **Link before you write.** Locate the sourced line first, then write the sentence around it. Never write the sentence and go hunting for evidence afterwards.
2. **Every article carries a Raw field.** It lists the raw files the article stands on. An article with no Raw field is not an article, it is a draft.
3. **Raw links point inside `raw/`.** Evidence that lives anywhere else is not evidence.
4. **Quote or derive, never blend.** A quote is word for word inside quote marks. A derived number says what it was derived from.
5. **Disagreement is recorded, not resolved.** When two sources conflict, both get cited and the article is marked as disputed.
6. **No fact without a date.** Undated claims rot silently.
7. **`raw/` is immutable.** A correction is a new raw file plus a new ingest line, never an edit.

## Article shape

Each article opens with a metadata block before the first section: what it covers, the date it was updated, and a Raw field listing the `raw/` files it stands on. The body follows, and everything load-bearing in it traces to one of those files. The article closes with what is still unknown, named as unknown rather than left out.

## What enforces this

- Write time: this rule book, applied by whoever is writing.
- Check time: the toolkit's evidence check when python3 is available, which reads each article's Raw links and looks for each literal in them. It reports, it never fixes.
- Nothing auto-corrects a fact. A fact mismatch is a mechanical report for a human.

## When a rule is wrong

Append the case to `_log/FORGE-PROPOSALS.md`; never edit this file.
