---
name: 0-no-slop
description: Strip AI-tell vocabulary, rhetorical templates (correctio, hypophora, tricolon abuse, epistemic hedging), formatting tells, and number-stuffing from generated prose so it reads as human-written. Use whenever producing prose meant for people, such as PR descriptions, design docs, one-pagers, emails, Slack posts, READMEs, or commit messages. Run it before 0-voice. Not for code or terse technical answers.
---

# No-Slop: De-LLM-ify Writing

## Purpose

Generated prose has a statistical fingerprint: specific overused words plus specific
overused sentence templates. This skill catches both before output ships.

## Called from other skills

When another skill says "run the no-slop check", that means Step 5, applied to the
whole output, with rewrites made in place. Do not print the checklist or narrate the
pass; only the cleaned text goes out. `0-voice` is the next pass when that skill is
present.

## Step 1: Banned lexical set (AI-tells)

Flag and replace on sight. No exceptions without a strong contextual reason.

General:

delve, tapestry, boast, realm, landscape, underscore, leverage (as verb), robust,
seamless, elevate, unlock, foster, resonate, testament, crucial, pivotal, nuanced,
multifaceted, game-changer, cutting-edge, smoking gun, load-bearing, grounded,
north star, table stakes, holistic, synergy, vibrant, journey (metaphorical),
navigate (metaphorical), unpack, dive in, deep dive, at the end of the day.

Engineering docs and PRs:

additionally, furthermore, moreover, in order to, utilize, ensure (when "make sure"
or nothing works), streamline, comprehensive, significantly, key (as adjective:
"key benefits"), various, enhance, facilitate, empower, "This PR ...", "This document
outlines ...", "This change introduces ...".

Replacement rule: cut the word entirely and see if the sentence still works (it
usually does). If not, use the flattest, most literal synonym, not a fancier one.

## Step 2: Banned rhetorical and syntactic templates

Name each shape so you can grep your own output for the shape, not just the words.

| Pattern | Name | Kill it by |
|---|---|---|
| "It's not X, it's Y" | correctio | State Y. Drop the denial clause. |
| "Not just X, but Y" | correlative auxesis | State the strongest claim once. |
| Compulsive rule-of-three lists | tricolon | Use however many items are true: 1, 2, 4, whatever. |
| "Whether you're X or Y..." | false-inclusivity hedge | Address the actual reader. |
| Question then immediate self-answer | hypophora | Answer. Cut the question. |
| "On one hand... on the other... it depends" | false-balance dialectic | Commit to a position or say you can't. |
| "In today's fast-paced/ever-evolving X" | throat-clearing | Delete the sentence. Start with the content. |
| "It's worth noting/important to note that" | epistemic hedge | Delete the phrase, keep the claim. |
| "In summary/conclusion, X is a powerful..." | peroratio | Don't restate the thesis. End on the last real point. |
| "I hope this helps!" / "Great question!" | phatic filler | Delete. |
| "may/might/could potentially" stacked | hedge stack | One hedge at most, or none. |
| "X. Y. Z." three one-word sentences for effect | staccato flourish | Write one normal sentence. |

## Step 3: Formatting tells

- No bolding mid-sentence unless flagging a genuine term of art.
- No bolded lead-ins on bullets ("**Performance:** ..."). Write the bullet as a sentence.
- No markdown headers for answers under about 150 words.
- No `Summary`, `Overview`, `Key takeaways`, or `Conclusion` sections on anything
  under a page. The text is the summary.
- No emoji in headings or bullets. Emoji only where an existing convention requires
  one (for example the `👈 THIS PR` marker in a PR train).
- Em-dashes: at most one per paragraph. Prefer commas or a period.
- Don't force a numbered list on things that aren't sequential or comparative.
- Don't turn two facts into a table. Tables start at three rows with two or more
  columns that vary.

## Step 4: Numbers

Generated docs stuff numbers into prose to look rigorous. Humans put one number where
it changes the decision and move the rest out of the way.

- A number earns its place in a sentence only if it changes what the reader decides.
  If it's colour, cut it or move it to a table.
- Round it. "about $40 a month", not "$39.87 per month". Keep precision only
  when the precision is the point.
- One number per sentence. Two numbers is a comparison; write the comparison
  ("the new parser is about twice as fast") or put it in a table.
- Every figure carries its window and its source: "about 5% of page loads
  over the last week ([dashboard](...))". A number with no window and no link is
  an assertion, not evidence.
- Supporting figures go in a table, a linked sheet, or an appendix, never in a
  paragraph. Prose says what the number means; the table says what it is.
- Percentages need a base. "3% of builds" is a fact; "3%" is not.

## Step 5: Self-check before output

Reread once, asking only:

1. Any word from Step 1? Cut it.
2. Any sentence matching a Step 2 shape? Rewrite flat.
3. Any Step 3 formatting tell? Strip it.
4. Any sentence with two or more numbers, or a number with no source? Fix per Step 4.
5. Would a blunt, busy human write this sentence, or does it sound like a LinkedIn
   post? If the latter, cut it by half.

## Notes

- This is about default generation style, not a permanent ban. "It's not X, it's Y"
  is a real rhetorical tool, just wildly overused by default. Use deliberately, not
  reflexively.
- Terse technical and code answers are mostly immune already. This skill matters most
  for PR descriptions, design docs, one-pagers, emails, Slack posts, and READMEs.
- When a house template supplies its own boilerplate (section helper text, a
  stakeholders table, a reviewer's-guide link), leave it alone. The rules apply to
  what you write, not to the template.
