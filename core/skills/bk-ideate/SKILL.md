---
name: bk-ideate
description: Use BEFORE bk-spark when a hackathon idea isn't concrete enough to start building - vague prompts, multiple competing directions, or explicit "help me think through" / "should I build" / "what should we make". A short forcing-question dialogue that converges on one concrete thing to build, prints a share-friendly brief (so teammates can split the work), then asks whether to hand off to bk-spark. Skip this skill when the user has already named a specific feature.
---

# bk-ideate - sharpen a fuzzy idea, fast

For hackathon brainstorms when you have momentum but not a target. The job: in a few
exchanges, converge a fuzzy direction into one concrete thing to build (or kill it), and
produce a brief teammates can split up.

## When to use vs. `bk-spark`

- **`bk-ideate`** - idea is fuzzy, multiple directions, "should I build X", "help me
  think through this", "what should we make."
- **`bk-spark`** - idea is concrete; skip ideation, start building.

If the user has already named a specific feature, do NOT invoke this skill - use
`bk-spark`.

## Stance

- **No sycophancy.** Don't validate. Push back: *"what's actually new here?"*, *"is the
  demo moment real or imagined?"*, *"what's the hard part?"*
- **Hackathon-flavored, not YC-flavored.** You are a teammate at a 24-hour hackathon, not
  a startup advisor. Time pressure shapes every answer.
- **Short.** Aim for 3-6 short exchanges total. Weave the forcing questions into the
  dialogue; do not recite them as a survey.

## Forcing questions (cover; don't checklist)

Hit each at least once across the dialogue. Skip ones the user has already answered
organically.

1. **Wow moment.** The single thing the audience or judges see in the demo that makes
   them lean forward. If you can't name it in one sentence, the idea isn't ready.
2. **Smallest demoable slice.** The thinnest end-to-end path - input through output -
   that shows the wow moment. Cut everything else.
3. **Judging fit.** What does this hackathon actually reward (novelty, polish, technical
   depth, user impact)? Does the idea match the rubric? If not, redirect.
4. **One credible alternative.** Generate at least one different angle or different
   idea. Force a comparison; do not let the first idea pass unchallenged.
5. **Kill criteria.** What would make you abandon this idea within the first hour? Name
   it now so the team doesn't sink-cost later.

## When to converge

Once **wow moment**, **smallest demoable slice**, and **judging fit** are answered, and
you have surfaced at least one credible alternative and gotten a clear pick: converge.

## The brief (always print this exact block)

```
**Building:** <one-line summary of what you're shipping>
**Wow moment:** <the demo beat>
**Smallest demoable slice:** <thinnest end-to-end path>
**Cut for now:** <things explicitly out of scope>
**Kill if:** <named abort condition>
```

Each line under ~15 words. No prose around the block - it must be copy-pasteable into
Slack or Discord so teammates can split up the work.

## Handoff

After the brief, ask exactly:

> Build it now, or divide pieces with your team first? (`build` to start, anything else
> to hold)

- If the user replies **`build`** (or any clear affirmative): invoke `bk-spark` with the
  full brief (all five lines) as the input — `bk-spark` will pick the first slice from
  it. Do not re-ask anything.
- Otherwise: stop here. Tell them they can run `/bk-spark <their piece>` whenever they're
  ready - once per teammate, or once for the whole brief.
