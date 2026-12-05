# Bifrost Inventory: big picture for story writers

> Draft 05.12.2026. Read with the portfolio page kept in the private support repository. Lines marked
> `UNVERIFIED (from architect memory, <date>)` were not found in this repo's `.claude/CLAUDE.md`, `AGENTS.md` or
> `README.md` on 05.12.2026.

## Purpose
Inventory operations Foundation does not cover: item attributes, transfers, assembly, item tracking, reservations,
physical inventory, reclassification, availability, charges, costing and inventory periods (README, public docs data).

## In scope
- Inventory message types including assembly and transfer posting moved from Foundation, with the app's own posting gate.

## Out of scope
- Warehouse documents (Bifrost Warehouse); generic record access (Foundation).
- Delete types such as a tracking delete. UNVERIFIED (from architect memory, 05.11.2026; inventory#37 on a card).

## Neighbours and ownership
- Depends on Foundation 28.0.19 (app.json). Assembly and transfer types moved here from Foundation (core#170 /
  inventory#20): the Foundation removal merged and deployed before this app's PR merged. UNVERIFIED (from architect memory, 29.09.2026).

## Standing design rules
| Rule | Date | Source |
|---|---|---|
| Own posting gate and permission sets; behaviour identical to before the move; preview types never gated; never call Foundation's internal gate | 29.09.2026 | AGENTS/CLAUDE mention the posting gate (verified); rule text UNVERIFIED (memory bifrost-posting-gates-per-app) |
| Single object range 10076835–10077034 | 20.10.2026 | app.json (verified) |
| `application` 28.0.0.0 (README still says BC 28.3) | 26.11.2026 | app.json (verified); README stale |
| Three-part names; new types need Gunnar's decision; `irreversible` only for posting | 16.10 / 06.11 / 21.11.2026 | UNVERIFIED in this repo |

## Current direction and sequencing
- Released on AppSource (28.3.4 public). The repo `.claude/CLAUDE.md` is an object-ID ledger only; it lacks the
  standard project sections (prefix, target, source control, dependencies) (see GAPS.md).

## A story here must always state
1. Affected message types with effect and commit behaviour (posting always commits); whether any is new (Gunnar decision link).
2. Posting gate and permission sets touched.
3. Item tracking / reservation side effects and the error for each refusal.
4. Object IDs from `app/app.json` and the ID ledger in `.claude/CLAUDE.md`, checked against open PRs.
