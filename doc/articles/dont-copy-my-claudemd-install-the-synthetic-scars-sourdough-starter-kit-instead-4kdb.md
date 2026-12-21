---
title: "Don't Copy My CLAUDE.md — Install the Synthetic Scars Sourdough Starter Kit Instead"
description: "Why copying someone else's static AI rules file rots on contact, and how a 10-second install of the Synthetic Scars Sourdough Starter Kit gives Antigravity, Claude Code, Codex, Cursor, and Gemini CLI a declarative Makefile DAG, an onboarding interview, and your own domain scars."
tags: ai, programming, productivity, softwareengineering
series: Synthetic Scars
---

## _Why copying somebody else's static `CLAUDE.md` gives you stale bread, and how to drop a living, cross-harness engineering workflow into your own repo in ten seconds._

Every time I publish an essay in the [Synthetic Scars series](https://dev.to/randalschwartz/series/44156) or show a workflow demo on a livestream, the exact same question lands in my inbox five minutes later:

_"Okay, Randal, I buy the theory. Makefiles instead of numbered checklists, isolated critic subagents, 4-vector scars—great. Where do I copy your `CLAUDE.md`?"_

Short answer: **you don't want my `CLAUDE.md`.**

If you drop my repo's rules file into your codebase, half of it is going to be irrelevant noise (my Dart/Flutter monorepo habits, my git conventions, my test runner scripts), and the other half is going to miss the exact landmines that wake _your_ team up at 3 AM. Worse, a giant static rules file starts rotting the afternoon you paste it in.

You want a **sourdough starter**—a small, living culture that wakes up inside _your_ repository, asks the right questions about _your_ engineering physics, and grows scars native to the bugs _your_ agents step on.

So that's what we built. It's called the **Synthetic Scars Sourdough Starter Kit** ([`synthetic-scars-skills`](https://github.com/RandalSchwartz/synthetic-scars-skills)), it's MIT-licensed, and you can install it across **Antigravity, Claude Code, Codex, Cursor, and Gemini CLI** in one command.

---

## 1. The 10-Second Install

Pick whichever harness you're running today:

### Google Antigravity (Full Plugin: 5 Skills + Universal `rules/AGENTS.md`)

```bash
agy plugin install https://github.com/RandalSchwartz/synthetic-scars-skills
```

Installing it as an Antigravity plugin wires up both the five skills below and the universal `rules/AGENTS.md` supervisory layer automatically.

### Claude Code, Codex, Cursor, Gemini CLI (`skills.sh`)

```bash
npx skills add RandalSchwartz/synthetic-scars-skills
```

Because `skills.sh` installs skills without Antigravity's global `rules/AGENTS.md` layer, you just run `workflow-interviewer` on Day 1 and let it compile a tailored `AGENTS.md`, `WORKFLOW.mk`, and `.scarignore` right inside your repo.

And that's all there is to the install. No Docker containers, no vector database to babysit, no SaaS dashboard asking for your credit card. Just plain Markdown, a `Makefile` DAG, and Git.

---

## 2. What's Inside the Jar (The 5 Skills)

Instead of one bloated 1,500-line prompt that collapses under its own token weight, the starter kit ships five focused skills that work together:

### 1. `workflow-interviewer`

Your Day-1 onboarding partner. Instead of guessing how your repository works, it runs a structured **6-probe Socratic interview** to pull out your real engineering invariants: how tests run, what must never be broken, which API boundaries are public, and which actions are irreversible. Out comes a bespoke `WORKFLOW.mk`, `.scarignore`, and starter scar packs (`core_systems_physics.md`, `git_workflow.md`, and yes—because it's me—`perl_polyglot.md`).

### 2. `senior-planner-mode`

For when a feature is too big or too slippery to start typing immediately. It interrogates and stress-tests your proposal against known invariants and failure modes _before_ you decompose it into tickets or touch a single source file.

### 3. `ticket-resolution-workflow`

The workhorse. Rather than a 20-step numbered checklist that agents cheerfully skip around when something fails, it models ticket execution as a **Stuart Feldman (1976) `Makefile` Directed Acyclic Graph**:

- Codebase archaeology before planning
- Explicit human plan approval before editing
- Red-to-Green TDD verification
- An isolated **Six-Pillar Adversarial Critic** that tries to break your diff before you ever review it
- Clean commit, push, PR bot triage, and landing gates where the human stays in the pilot's seat

### 4. `create-a-make-directed-skill`

A meta-skill for turning your own team's fragile imperative checklists (_"Step 1... Step 2... Step 14..."_) into declarative dependency graphs where dirty state automatically forces re-verification.

### 5. `field-scar-reporter`

The newest piece of the kit, and the one I'm most excited to see people kick the tires on. When a session surfaces a genuinely nasty agent failure mode, you invoke `field-scar-reporter`. It runs completely standalone—zero external scripts, zero local repo assumptions—scrubs private org names, URLs, paths, and secrets by default, and writes a clean, self-contained `field_scar_report.md` outside your tracked git tree.

---

## 3. Why a 4-Vector Scar Beats "Don't Do That"

If you've ever written `"NEVER forget to dispose stream subscriptions"` into a rules file and watched an LLM cheerfully forget it twenty minutes later, you've already met the Pink Elephant problem. Under token load, raw negative rules get diluted away by the high-probability tutorial patterns baked into the model's weights.

That's why `field-scar-reporter` (and the public catalog at [syntheticscars.org](https://syntheticscars.org)) encodes every failure mode using four distinct vectors:

- **The Wound**: The exact runtime crash, compiler error, deadlock, or silent data corruption.
- **The Trap**: The seductive, high-probability naive completion the model's weights _wanted_ to emit.
- **The Circuit Breaker**: The explicit signal and permission to halt forward momentum and reject the happy path without guilt.
- **The Permanent Reflex**: The concrete, orthogonal check or structural pattern required instead.

You're naming the exact attractive trap the model is about to walk into, giving it a hard stop sign, and handing it the safe exit ramp.

---

## 4. A 5-Minute Day-1 Walkthrough

If you want to try this on a real repo—say a Flutter app, a Dart package, a TypeScript service, or a crusty internal Perl tool—here is the shortest path from zero to running:

### Step 1: Install the starter kit

Run `agy plugin install` or `npx skills add` above.

### Step 2: Bootstrap your repo

Open your agent in your project and say:

> _"Interview me with `workflow-interviewer` to bootstrap `WORKFLOW.mk` and `AGENTS.md` for this repository."_

Answer the six probes directly (especially the ones about what breaks CI and what you never want an agent to do unsupervised).

### Step 3: Run one real ticket

Pick a small, real bugfix or feature and let `ticket-resolution-workflow` walk it through archaeology, plan approval, Red-to-Green TDD, and the adversarial critic. Watch how different the review feels when the agent has to prove its assertions before asking you to approve a commit.

### Step 4: Capture your first scar

When the agent inevitably hits a quirk unique to your stack—and you have to nudge it out of a dead end—run:

> _"Run `field-scar-reporter` on this session."_

Open the generated `field_scar_report.md` and read it. Even if you never share it with anyone outside your team, seeing your own failure modes distilled into `Wound / Trap / Circuit Breaker / Reflex` is eye-opening.

---

## 5. Caveats: This Is a Living Work in Progress

I'm not going to pretend this is a shrink-wrapped enterprise product with a glossy marketing site and a 24/7 support desk. It's a working craftsman's toolbox that grew out of hundreds of real production tickets—and we're still sharpening the blades.

A couple of things are deliberately _not_ automated yet:

- **No auto-emailing or telemetry phone-home**: `field-scar-reporter` writes a local scrubbed `.md` file and stops right there. It never sends anything anywhere.
- **Central registry & provenance are next**: Before we open the floodgates to community scar submissions, we need to design provenance, trust tiers, anti-poisoning checks, and empirical verification so the public catalog stays signal instead of noise. Generating local `field_scar_report.md` files right now lets early adopters see what _would_ be shared—and helps us shape the format before automating ingestion.

---

## 6. Come Kick the Tires

If you're curious, grab the kit, run `workflow-interviewer` on a real repository, and see what happens:

- **Sourdough Starter Kit (MIT)**: [github.com/RandalSchwartz/synthetic-scars-skills](https://github.com/RandalSchwartz/synthetic-scars-skills)
- **Public Research Mirror (`PAPER.md`, `THEORY.md`, `PUBLIC_SCAR_REGISTRY.md`)**: [github.com/RandalSchwartz/SyntheticScars](https://github.com/RandalSchwartz/SyntheticScars)
- **Public Paper, Theory & Searchable Scar Catalog**: [syntheticscars.org](https://syntheticscars.org)
- **RoboPerl Winter 2026 Talks**: [Keynote](https://www.youtube.com/watch?v=xipesunZ0VU) & [Technical Deep Dive](https://www.youtube.com/watch?v=6LmeIHyNjnk)
- **Full Article Series**: [DEV.to — Synthetic Scars](https://dev.to/randalschwartz/series/44156)

And if you try it out and hit a rough edge—or generate a `field_scar_report.md` you're proud of—reach out to me (`@RandalSchwartz`) and tell me where it bent, where it held, and what you'd want to see before we wire up community submissions.

After all, the whole point of a sourdough starter is that you don't hoard it in one kitchen. You share a spoonful and see what everybody else bakes with it.
