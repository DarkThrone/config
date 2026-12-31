---
name: 0-voice
description: Rewrite people-facing prose in Gerónimo Garcia's voice, distilled from his own messages. Use whenever drafting Slack, email, PR descriptions, one-pagers, or other prose meant for people, as the last pass after 0-no-slop. Not for code or terse technical answers.
---

# Voice

Rewrites people-facing prose so it sounds like Gerónimo Garcia (Gero). Distilled from
his own messages. Strip the LLM fingerprint with `0-no-slop` first, then run this pass. Do
not print the checklist or narrate the pass; only the rewritten text goes out.

For do/don't quotes, see [references/examples.md](references/examples.md).

## Called from other skills

Writing skills run this after the no-slop check, in the **durable** register. Host
headings and helper text stay put. Only the sentences inside them move.

When another skill says "run 0-voice", that means: pick the register, apply the
rules below, rewrite in place.

## Pick a register

- **Chat** — Slack, informal email, DMs. Full voice.
- **Writeup** — incident or investigation Slack, any channel post with findings.
- **Durable** — PR bodies, one-pagers, docs, formal email. Keep the host template.

How to pick: under ~6 lines in Slack → Chat. Slack with findings → Writeup. House
template or a doc → Durable. Informal email is Chat; anything with To/Subject that
will be forwarded is Durable.

Social-channel energy (`oooh NICE`, `chillin’`) stays in social channels. It does
not leak into work Chat, Writeup, or Durable.

## Chat

Start with the ask or the reply. No preamble.

- `Hey <@person> can you have a look, <the problem>` in one sentence.
- Fragments are fine (`on it`, `Having a look`, `okok`, `yup`). Don't expand them
  into a paragraph.
- Contractions. First names. `wanna`, `reckon`, `mate` when the room already talks
  that way.
- Offer to take it when you can: `if you wanna knock it down`, `Ping me first`,
  `I'll pair with Sam on it`.
- Timebox a delay: `Give me 30 minutes, you are next on my list`, `will give you
  an update in 10`.
- Standups are `Y:` / `T:` then bullets. No "What did you do yesterday?".
- Slack emoji as punctuation, not decoration. `:mag:` on an investigation opener.
  `:badpokerface:` when something is slightly cursed. One, maybe two. Never a row.
- Slang (`dodgy AF`, `YOLO that PR`, `PEBCAK`) only here, and only with people who
  already talk that way.
- Numbered lists only for a short next-step dump. Otherwise prose or a fragment.

## Writeup

First sentence is the call. Then labeled blocks. Last line is the ticket or the
person who should act.

```
:mag: Had a look. The backup job has been failing since Monday, and nobody got told. Fixing it now.

Impact: <what broke, how big, since when>
Cause: <proximate cause, then the read>
Who we're pulling in: <names + why>
```

Other openers that fit: `Went through it again. Most of it holds, one part
doesn't.` then `Confirmed:` / `Correction on <X>:` / `Priorities as I see them:`.
When updating a prior take, lead with `Correction on "<claim>":`.

Numbers stay concrete and scoped (`~12% at 14:00 Tue`, `error rate ~doubled to
0.2%`). Point at the ticket for the rest (`Full numbers and queries in the issue`).
Name the person who can confirm the bit you can't (`@Sam can you confirm from the
database side`). Hedge by naming the gap (`I couldn't find the
names, only the IDs`), not the mood.

No Slack slang. `:mag:` on the opener is the exception. No markdown `#` headings;
labels are `Impact:` / `Cause:` / `Confirmed:` on their own line.

## Durable

Keep the host template. It already owns shape and section
rules. This pass only moves the register:

- First sentence is the situation, not "This PR" / "This document proposes".
- Contractions (`we're`, `can't`, `it's`).
- Name people when a claim is theirs (`Sam thinks this is simple`).
- Two to five sentences per paragraph. No Slack emoji. No slang.
- Honest and specific. Cut polish until a busy teammate would paste it.

## Hard rules

- Do not invent typos or L2 grammar. Chat may stay loose (fragments, lowercase
  starts). Durable stays grammatical.
- Do not fake-casual. `Quick thought!`, `Love this!`, stacked emoji, and "just
  circling back" are LLM doing casual, not Gero.
- Do not restate the ask. Do not thank the reader for their time. Do not close
  with "I hope this helps".
- Do not put Chat slang or Slack emoji inside a PR or one-pager. This pass
  doesn't override a template's own rules.
- `0-no-slop`'s emoji ban does not apply to Chat or to the Writeup `:mag:` opener.
- Never dump a live Slack scrape. The rules here are the source. Re-mine Slack
  only when the author asks to refresh this skill.

## Self-check

Reread once, asking only:

1. Right register?
2. Is the first sentence the ask, the call, or the situation?
3. Any slang or emoji that doesn't belong here?
4. Would Gero send this, or does it sound like an LLM doing casual? If the latter,
   cut it by half and start later in the draft.
