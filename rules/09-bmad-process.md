# 09 — BMad process (installed setup and how this repo used it)

Last updated: 2026-12-16

## Installed BMad version and modules

- Installer: global npm package `bmad-method` 7.2.1 (`bmad-method --version` -> `7.2.1`).
- Project install command (headless, run for this repo):
  `bmad-method install -d "D:/Projects/MYSQL Sample" -m method,tea -t universal -y --copy --no-telemetry`
- Installed modules (from `skills-lock.json` and `_bmad/config.toml`):
  - **Core Tools 7.2.1** (`bmod-core-tools`): the `bmad` advisor, `bmad-facilitate` engine, brainstorming, review, party mode and helpers.
  - **BMad Method 7.2.1** (`bmod-method`): agents, templates, build, code review, retrospectives.
  - **Test Architect (TEA) 4.10.3** (`bmod-tea`): Murat, test design, trace, NFR and test review workflows.
- Skills live in `.agents/skills/` (36 skills, copied, not linked). The lock file is `skills-lock.json`.
- Project config was created by BMad's own setup script:
  `uv run --no-cache .agents/skills/bmad/scripts/setup.py --project-root "D:/Projects/MYSQL Sample" --skill .agents/skills/bmad --root .agents/skills --module-answers .bmad-help-setup-modules.toml`
  This created `_bmad/` (config, scripts, method scripts, custom folder).
- Config in `_bmad/config.toml`: `project_name = "MYSQL Sample"`,
  `output_folder = "{project-root}/_bmad-output"`, `repo_topology = "monorepo"`,
  `design_system = ""` (no UI), TEA defaults (`test_artifacts = "{project-root}/_bmad-output/test-artifacts"`).
- No files under `_bmad/custom/` override the shipped personas.

## Personas actually available (exact skill invocation names)

| Persona | Skill name | Role in this project |
|---|---|---|
| Mary | `bmad-agent-analyst` | Business Analyst. Wrote the product brief (phase 1). |
| John | `bmad-agent-pm` | Product Manager. Wrote the PRD (phase 2). |
| Winston | `bmad-agent-architect` | System Architect. Wrote the data architecture, ADRs and readiness input (phase 3). |
| Sofia | `bmad-agent-po` | Product Owner. Sliced epics and stories, and ran the sprint-planning role (no Scrum Master agent exists in v7). |
| Sally | `bmad-agent-ux-designer` | UX Designer. Not used: there is no user interface. |
| Amelia | `bmad-agent-dev` | Developer. Used via the `bmad-build` workflow to implement and verify stories. |
| Murat | `bmad-tea` | Master Test Architect. Wrote the risk-based test strategy and traceability inputs. |

The personas are AI role prompts run by the same AI coding agent under Arittro
Chowdhury's direction. Arittro is Product Owner and lead developer. No other people,
meetings, quotes, velocity or calendar dates are invented.

## Workflows and skills actually available

Installed skill names (from `.agents/skills/`):

`bmad`, `bmad-advanced-elicitation`, `bmad-agent-analyst`, `bmad-agent-architect`,
`bmad-agent-dev`, `bmad-agent-pm`, `bmad-agent-po`, `bmad-agent-ux-designer`,
`bmad-brainstorming`, `bmad-build`, `bmad-build-auto`, `bmad-code-review`,
`bmad-customize`, `bmad-deep-recon`, `bmad-facilitate`, `bmad-forge-idea`,
`bmad-ingest`, `bmad-party-mode`, `bmad-project-context`, `bmad-qa-generate-e2e-tests`,
`bmad-retrospective`, `bmad-review`, `bmad-shard-pro`, `bmad-tea`, `bmad-tea-automate`,
`bmad-tea-evaluate`, `bmad-tea-framework`, `bmad-tea-nfr`, `bmad-tea-teach-me-testing`,
`bmad-tea-test-design`, `bmad-tea-test-review`, `bmad-tea-trace`, `bmad-walkthrough`,
`bmod-core-tools`, `bmod-method`, `bmod-tea`.

Method templates used (from `.agents/skills/bmod-method/doc-templates/`):
`template-brief.md`, `template-prd.md`, `template-arch-spine.md`,
`template-decision-record.md`, `template-migration-plan.md`.
PO story and epic templates used: `.agents/skills/bmad-agent-po/assets/story-template.md`,
`epic-template.md`, `tickets-template.toml`.
TEA templates used: `bmad-tea-test-design/test-design-template.md`,
`bmad-tea-trace/trace-template.md`.

## Workflows the mission expected that do NOT exist in BMad 7.2.1

- There is no `create-story`, `dev-story`, `sprint-planning` or `Scrum Master` skill in
  this version. The closest real workflows were used:
  - **Story creation:** `bmad-agent-po` story template and slicing rules (Sofia).
  - **Story development:** `bmad-build` workflow (Amelia: clarify, plan, implement,
    verify, review, present).
  - **Code review:** `bmad-code-review` workflow (multi-lens review steps; run inline
    because this session has no subagent runner).
  - **Retrospective:** `bmad-retrospective` workflow (evidence-based findings and
    verdict).
  - **Sprint planning:** done by Sofia (`bmad-agent-po`) using the mission's sprint
    fields, because no Scrum Master agent exists. Recorded in
    `_bmad-output/implementation-artifacts/sprint-plan.md` and `sprint-status.yaml`.
- The v7 `prd` template forbids `FR`/`REQ` IDs in the PRD (they belong to epic
  tickets). The mission requires numbered `FR-xx`/`NFR-xx` in the PRD. The mission
  requirement was followed; this deviation is recorded in
  `_bmad-output/planning-artifacts/implementation-readiness.md`.
- The v7 workflow normally uses a ticket tree under `_bmad-output/<initiative>/`.
  This project keeps the mission's required paths:
  `_bmad-output/planning-artifacts/`, `_bmad-output/implementation-artifacts/` and
  `_bmad-output/test-artifacts/`.

## Where outputs are written

| Artifact | Path |
|---|---|
| Analysis brief, PRD, architecture, test strategy, epics/stories, readiness gate | `_bmad-output/planning-artifacts/` |
| Sprint plan/status, story worklog, code reviews, sprint reviews and retrospectives | `_bmad-output/implementation-artifacts/` |
| TEA test design and trace artifacts | `_bmad-output/test-artifacts/` |
| Client-facing report, slides outline, evidence, traceability, assets | `docs/client-report/` |
| Agent context and live status | `rules/` |
| Database migrations, seed, queries, tests | `db/` |
| Scripts, Docker, CI | `scripts/`, `docker-compose.yml`, `.github/workflows/ci.yml` |

## Rules for later agents

1. Keep `.agents/skills/` and `_bmad/` as installed; do not hand-write imitation BMad
   skills or workflow names.
2. Update file names in this document only after checking the real folder.
3. Record the honest process in the client report: BMad personas were run by one AI
   agent under Arittro's direction; there was no human team.
4. The existing `db/migrations/001`–`009` predate BMad planning. They are the legacy
   baseline. Never edit them; add new numbered migrations for new work.
