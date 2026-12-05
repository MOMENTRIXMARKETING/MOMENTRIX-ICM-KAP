# Rule Book - Style

Binds: how a page is assembled. Headings, tables, links, dates, numbers, fences. What the writing sounds like lives in `_config/voice.md`. This rule book is not a skill and not documentation. It binds.

## Quick Reference

| Element | Rule |
|---|---|
| Headings | `##` for sections, `###` sparingly, never skip a level |
| Tables | header row plus separator row, pipes at both ends, no blank cells |
| Links | relative. Same folder: `file.md`. Sibling folder: `../other/file.md` |
| Dates | ISO, `YYYY-MM-DD`, always |
| Numbers | as written in the source, units attached, no rounding without saying so |
| Emphasis | bold for the one word that carries the row, italics almost never |
| Lists | hyphen bullets, numbers only when order matters |

## Structure

1. The first line says what the document is. Not why it matters, what it is.
2. Headings are nouns or verbs, never questions.
3. A table beats a list when there are two columns of information. A list beats a paragraph when there are three or more items.
4. Every path is written in backticks and points at something that exists.
5. Fenced code blocks open and close. An unbalanced fence eats the rest of the file.

## Code Fences

Three backticks for a normal block. Name the language when it is code. A block that itself contains a fenced block uses four backticks on the outside and three on the inside, otherwise the inner fence closes the outer block early and everything after it renders as prose. Count the fence lines before saving. An odd count means one is unclosed.

## Tables Over Prose

If a paragraph is really three parallel facts, make it a table. Routing, inputs, outputs, terms and rules are all tables. Prose is for the sentence that explains why the table looks like that.

## When a rule is wrong

Append the case to `_log/FORGE-PROPOSALS.md`; never edit this file.
