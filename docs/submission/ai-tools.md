# AI tools used to build Suwa Maga (draft)

> **A draft for a person to edit, not the submission.** Compiled on 8 Dec 2026 with `main` at commit `2863cdd`, brought up to `fac76a6` the same day, and then to `d740773`. A further pass the same day, after the one agent review of that pass's pull request (#139), read again the comments on #4 and #136 and PR #140, between 08:44 and 09:17 UTC, and brought the counts up to PR #140, which was merged at 09:07 UTC and put `main` at `a86c4f0`. A sentence that a person must check ends with `[confirm before submitting]`. The hackathon's challenge page (https://hack.devfest.lk/challenge/, read 8 Dec 2026) asks for every AI tool used to build the project, and says AI coding assistants are allowed. The template's field for it is "AI tools used to build it", in the section "How you built it", which is not scored and is required. The text for that field is in `write-up.md`; this file is what it rests on (V4).

## How this list was made

- Every merged pull request's description was read: `gh pr list --state merged --limit 200 --json number,title,body`. That is **57 merged PRs**.
- **55** of them have an "AI tools used" section. **2 do not: #1 and #23.**
- `docs/ai-tools/` was read. It holds one log, `JanakaSandaruwan.md`, with one row.
- Each PR's "Agent review" comment was also read, for the tool the reviewer names. 56 PRs have one; #1 has none.
- A tool is on this list only if a PR or a log says it was used. Nothing was added from memory or guessed from the code.
- The pass at `d740773` read in full the four PRs merged since the count at `fac76a6`: #129, #132, #133 and #138, each with its review comment and its "Merge decision" or "Merge note" comment. For the other 52 it ran the command again and checked by script that the section and the review comment are still there and still name Claude Code. The same script searched the 54 sections for the names of other tools (Antigravity, Gemini CLI, Copilot, Cursor, ChatGPT, Codex) and found none. It did not read those 52 again. A later pass the same day read in full PR #140, merged after that count: its section, its review comment and its "Merge decision" comment. Its section names no other tool. That pass ran the command again for the counts, and did not read or script-check the other 56 again.

## The list

The records name **one** AI tool.

### Claude Code (Anthropic), with the Claude Opus 5.5 model

**In one sentence.** Claude Code, Anthropic's coding agent, wrote the app's code and tests, the content checker and the eval tool, drafted the clinical content from cited public sources (the Sinhala and Tamil drafts included), drafted the Sinhala and Tamil of the app's own screens (148 strings in each language), wrote the 186 extraction scenarios for the Gemini eval, edited the project documents in the PRs listed below, and reviewed every merged PR except #1 in a separate session that had not written it.

**Where it is named.**

- The "AI tools used" section of 55 PRs: #26, #27, #31, #33, #36, #37, #38, #41, #42, #43, #47, #48, #49, #53, #57, #58, #60, #61, #66, #67, #68, #71, #73, #74, #75, #79, #80, #81, #83, #84, #85, #86, #90, #91, #93, #96, #97, #99, #100, #103, #104, #105, #108, #110, #111, #118, #119, #121, #125, #126, #129, #132, #133, #138, #140.
- `docs/ai-tools/JanakaSandaruwan.md`, 5 Dec 2026: it set up the shared agent rules, the skills, the claim scripts, the task list and the templates, and created the task issues. That is the work in PR #23.
- The "Agent review" comment on 56 PRs (every merged PR except #1). Each names Claude Code, or a Claude Code subagent, with Claude Opus 5.5 as the reviewer.

**What it did, by kind of work.** Each PR is in one row.

| Kind of work | PRs |
| --- | --- |
| App code and its tests | #27, #36, #37, #38, #41, #42, #48, #49, #53, #57, #61, #66, #68, #71, #73, #74, #75, #80, #91 |
| The scenario harness, acceptance tests and other test-only changes | #60, #67, #90, #93, #96, #108, #111 |
| The content checker (`tools/bundle`) and the CI file | #43, #83, #100, #104 |
| Platform settings for Android and iPhone (the microphone, the 1990 dial, Android backup off) and their test | #118 |
| The Gemini model the app calls, its location and its settings, with their tests, a help line in the eval tool and the lines of the architecture document that describe them | #140 |
| Clinical content drafted from cited public sources, with its scenarios and its Sinhala, Tamil and romanised drafts | #81, #84, #85, #86, #99, #103, #105, #110, #119, #125 |
| The extraction scenarios for the Gemini eval: 186 typed sentences and the answers expected from each, with their Sinhala, Tamil, romanised and code-mixed drafts | #133 |
| The app's own Sinhala and Tamil strings, as drafts marked for a native speaker, with the test that pins the marker and one sentence in a requirements note | #126 |
| Requirements, architecture and process documents. #132 also reworded the descriptions of 20 English strings and one test's name | #26, #31, #33, #47, #58, #79, #97, #132, #138 |
| The submission drafts in `docs/submission/`, this file among them. #129 also changed section 4 of the review checklist and one sentence of `AGENTS.md` | #121, #129 |

PR #38 also wrote the Gemini prompt, the response schema and the eval tool (`content/model/`, `tools/eval/`).

**Other things the PR sections say it did.**

- **Reviewed another session's work.** The sections of #38, #99, #100, #125, #129, #138 and #140 name a separate Claude Code agent as the reviewer. The review comments show the same for 56 PRs.
- **Ran several sessions at once as an orchestrator.** Named in #33, #43, #93, #99, #100, #129, #132, #138 and #140.
- **Read sources on the web** with its own search and page-fetch tools: one web search in #38; the cited public sources in #85 (also PDF text extraction) and #86; the Android backup documentation and a lint check's source in #118; the hackathon's public page in #121; Google's pages on the model, and the source of the `firebase_ai` package, in #140.
- **Broke the code on purpose to check that a test fails.** Recorded in #36, #37, #38, #41, #42, #48, #49, #53, #57, #74, #111 and #118.
- **Wrote scripts that are not in the repo.** #125 generated its numbered lists of patterns with one. #126 used others to put the Sinhala and Tamil values in place and to check them. #133 wrote two to check its scenarios, one of which is printed in full in the PR's description.
- **Drafted the Sinhala and Tamil a patient reads.** #48 wrote none of the app's own strings ("Wrote no Sinhala or Tamil translations."), and they stayed copies of the English until #126. There Claude Code wrote all 296 values, 148 in each language, the safety strings among them: the emergency card, the urgency lines, the "this is not a diagnosis" lines and the prototype notice. Its section says: "No person wrote or checked any value." Each file marks them as agent drafts in its `@@x-status` line. The requirements ask that safety-critical strings be translated by a person (L5) and reviewed by a native-speaker clinician (L6); neither is met, and #50 is the native speaker's check. The other Sinhala and Tamil it drafted is in the clinical content, in the red-flag patterns and the scenario sentences (most lately #125), and in the iPhone's microphone prompt (#118). Each of those files is marked as an unchecked draft at the top, apart from the directory, a CSV with no comment line, whose mark is in PR #81 and on #50. `[confirm before submitting]`
- **Drafted Sinhala and Tamil that only the eval reads.** #133 wrote 128 sentences in Sinhala script, Tamil script, romanised Sinhala, romanised Tamil and code-mixed form, and the answers expected from each of the 186 scenarios. No patient reads them. No native speaker and no clinician has read them either, and each of the five files with Sinhala or Tamil says so at the top (#50 lists them). No scenario has been sent to Gemini. `[confirm before submitting]`
- **Took decisions that the repo's rules, or a PR's reviewer, put in front of a person.** This is in PR and issue comments, not in an "AI tools used" section. The orchestrator session decided that an agent would draft the app's Sinhala and Tamil strings, after it asked a person and had no answer (#124; the comment of 8 Dec on #50); that choice touches a requirement (L5), which the repo's rules keep for a person. On PR #125 it chose between two errors, twice, in the patterns for a baby's age. No record shows a person was asked, and there it was the PR's reviewer, not the repo's rules, that put the choices in front of a person: clinical content is off the "Needs a person" list for M1 (#76). On #135 it chose that an extraction scenario's `expect` needs no cited source, which narrowed a line of the review checklist that says "is a blocker" (PR #138). No person was asked, and the rule says so in place. The agent reviews of PR #125, PR #126, PR #129, PR #132 and PR #140 each said "Needs a person: yes"; the orchestrator merged all five, quoting a standing instruction of 7 Dec 2026 from the repo's owner, and recorded each choice in a "Merge decision" comment so that a person can reverse it. The quotation is the session's own: the repo holds no other record of the instruction. Those comments are signed "orchestrator" and do not name its tool; the PR sections that do name an orchestrator's tool (#33 and #100) name Claude Code. `[confirm before submitting]`

**The model.** 33 PR sections name the model as Opus 5.5, as "Claude Opus 5.5" or as "Opus 5.5" after "Claude Code": #26, #27, #31, #33, #36, #37, #38, #41, #42, #43, #47, #48, #49, #53, #57, #58, #60, #85, #93, #99, #108, #110, #111, #118, #119, #121, #125, #126, #129, #132, #133, #138, #140. The other 22 say "Opus" or "Claude Opus" with no version: #61, #66, #67, #68, #71, #73, #74, #75, #79, #80, #81, #83, #84, #86, #90, #91, #96, #97, #100, #103, #104, #105. Their review comments name Claude Opus 5.5. A person should confirm those 22 also used Opus 5.5 before the form says so. `[confirm before submitting]`

**What a person did.** The records show a person making decisions that agents may not make: for example the 6 Dec decision that the content is an unreviewed prototype (#76), and the application id (comment of 5 Dec on #4). More are recorded only as an agent session's quotation of what a person typed: the choice of the replacement Gemini model, and then of the Vertex AI location `global` (two comments of 8 Dec on #136; the second answer was relayed through another session); the request to create the cloud project, the yes to registering the apps and to the Firebase console steps, and the decision that no API key is committed (comments of 8 Dec on #4; the last was relayed too); and the go-ahead to open PR #133 after the coding agent's own attempt was refused (its "Merge note" comment). PR #133 also says a person ran the eval tool's own checks in a terminal, as an agent session relayed it. The records also show the decisions on #124, PR #125 and #135 that an agent session took in a person's place (the last bullet above), under a standing instruction that the session's own comments quote from a person. A person should confirm or reverse those before the form says who decided what. No clinician and no native-speaker translator has worked on the project yet (#50, #21). `[confirm before submitting]`

## The Google AI product inside the app

This is not a build tool, and it is listed so nobody adds it to the list above by mistake.

- The app is built to call **Gemini on Vertex AI, through Firebase AI Logic** (`app/lib/gemini/gemini_model.dart`, `firebase_gemini_transport.dart`).
- **The model.** On `a86c4f0` the code names `gemini-3.5-flash-lite` at Google's `global` location, with the thinking level `MINIMAL` and no temperature (`app/lib/gemini/gemini_model.dart`; PR #140, for #136, merged on 8 Dec 2026). Until then it named `gemini-2.5-flash` in `asia-south1`. #136 records that Google's model lifecycle page, read on 8 Dec 2026, lists that model with a retirement date of 20 October 2026, and a comment of 8 Dec on #4 records a test call to it that returned 404. Two comments on #136 record that a person chose the model, and then the location; each quotation is an agent session's, and the one for the location was relayed. With `global`, Google gives no guarantee of where a patient's words are processed (write-up, "Risks and safeguards", Privacy). No temperature is sent, so extraction cannot be pinned to repeat, and one eval run is a sample (`docs/architecture.md`, The Gemini call). This file's compiler did not read Google's pages. Write here what `gemini_model.dart` says on the commit that is submitted. `[confirm before submitting]`
- **Calls to Gemini so far.** No record shows the app or `tools/eval` calling Gemini. PR #38 says its eval tool "has **not been run** against Vertex AI". PR #133, which wrote the scenarios for that tool, says no call to Gemini or Vertex AI was made. The repo holds no Firebase config (#4). One comment of 8 Dec 2026 on #4 records three test calls that an agent session made straight to Vertex AI, at a person's request. Each had a one-line prompt that asked for a one-word reply, and no patient text. `gemini-3.5-flash-lite` answered at `global` and at `asia-south1`, and `gemini-2.5-flash` returned 404 at `global`. They were made to see whether the models answer. Nothing was built with them, so Gemini is still not a build tool here. They are all that calls have shown. The "Merge decision" comment on PR #140, the PR that changed the model, says that its author, its reviewer and the session that merged it made no call. This file's compiler read the comments, not a log. `[confirm before submitting]`
- If Gemini is called again before the submission (the app's first call and the first eval run in #4, the spoken Sinhala test in #12), log it and say here what it was used for. `[confirm before submitting]`

## Named in the repo, with no record of use

These are not on the list. Add one only if a person did use it, and log it first.

- **Google Antigravity.** `AGENTS.md` and PR #23 set the repo up so Antigravity can work in it. The challenge page gives bonus points to a team that used it to build the project, and asks for a yes with a screenshot of the project in Antigravity as proof (write-up, "Bonus points"). `docs/ai-tools/README.md` shows "Antigravity (Gemini 3 Pro)" only as an example of the log's format. No PR and no log records any work done in Antigravity. If someone on the team used it, add a row to `docs/ai-tools/<github-username>.md` through a docs PR, then add it here; the bonus answer depends on it, and it is a person's answer (#22). `[confirm before submitting]`
- **Gemini CLI.** `AGENTS.md` names it as an agent that may read the rules. No record of use.

## Gaps a person must close

1. **The first commit has no log.** `9eef319`, "Add requirements and M1 UI design", went to `main` without a PR. No log says whether an AI tool helped write `docs/requirements-and-ux.md` or draw `design/m1-app-ui.html`. If one did, add it to `docs/ai-tools/` and to this list. `[confirm before submitting]`
2. **PR #1 has no AI tools section** and names no tool. It added `docs/architecture.md` and `docs/m2-clinic-alerts.md`. Same question, same fix. `[confirm before submitting]`
3. **PR #23 has no AI tools section.** Its work is covered by the row in `docs/ai-tools/JanakaSandaruwan.md`, and its description ends with a "Generated with Claude Code" line. Nothing to add unless another tool was used.
4. **PRs merged after this was compiled.** One was open when this was written, and it is not in the counts above: PR #139, which put these drafts in the template's shape and brought this file up to `a86c4f0` (for #134, T61). Its "AI tools used" section names Claude Code with Claude Opus 5.5. Run the command at the top again just before submitting and update the counts. `[confirm before submitting]`
5. **The video and anything else made outside a PR.** If an AI tool helps with captions, a voice-over, editing or translation, add a row to `docs/ai-tools/<github-username>.md` and add it here. `[confirm before submitting]`
6. **The cloud and Firebase console work of 8 Dec has no log.** The comments of 8 Dec 2026 on #4 record that an agent session set up the cloud side at a person's request or yes: the project's Firebase and APIs, the two app registrations, phone sign-in, the App Check debug tokens, and the three test calls above. That is work done with an AI tool outside a PR. The comments call it a person's "parent session" and do not name its tool, and `docs/ai-tools/` has no row for it. A person who knows which tool it was adds the row, and then this list (checklist step 9). `[confirm before submitting]`

## Every merged PR, and how its section names the tool

| PR | Task | What it was | Tool and model, as its "AI tools used" section says |
| --- | --- | --- | --- |
| #1 | none | Architecture and M2 design documents | no section |
| #23 | T01 | Workflow setup | no section; logged in `docs/ai-tools/JanakaSandaruwan.md` as Claude Code (Claude Opus 5.5) |
| #26 | T22 | Engine and possible-causes line: requirements and design | Claude Code (Claude Opus 5.5) |
| #27 | T02 | App skeleton and contracts | Claude Code (Claude Opus 5.5) |
| #31 | T23 | Spoken answers and E3: the decision | Claude Code (Claude Opus 5.5) |
| #33 | T24 | C9 and F4: the decisions | Claude Code (Claude Opus 5.5), as orchestrator |
| #36 | T08 | Red-flag matcher | Claude Code (Claude Opus 5.5) |
| #37 | T09 | Differential engine and card builder | Claude Code (Claude Opus 5.5) |
| #38 | T10 | Gemini extraction | Claude Code (Claude Opus 5.5); a separate agent reviewed |
| #41 | T15 | Outcome card, emergency card, 1990 button | Claude Code (Claude Opus 5.5) |
| #42 | T14 | Assessment screens | Claude Code (Claude Opus 5.5) |
| #43 | T04 | Content bundler and checks | Claude Code (Claude Opus 5.5), run by the orchestrator |
| #47 | T25 | Docs catch-up | Claude Code (Claude Opus 5.5) |
| #48 | T13 | Language picker and app strings | Claude Code (Claude Opus 5.5) |
| #49 | T17 | Assessment flow | Claude Code (Claude Opus 5.5) |
| #53 | T26 | Engine: when to keep asking | Claude Code (Claude Opus 5.5) |
| #57 | T12 | Sign-in, profile, on-device storage | Claude Code (Claude Opus 5.5) |
| #58 | T27 | A1/A2: the sign-in decision | Claude Code (Claude Opus 5.5) |
| #60 | T18 | Scenario and acceptance tests | Claude Code (Claude Opus 5.5) |
| #61 | T28 | Engine: the cap on a shared band | Claude Code (Opus) |
| #66 | T29 | Assessment screens: fixes | Claude Code (Opus) |
| #67 | T31 | Acceptance: first open | Claude Code (Opus) |
| #68 | T30 | Engine: deeper gates | Claude Code (Opus) |
| #71 | T32 | Open prompt: voice notices | Claude Code (Opus) |
| #73 | T16 | Tips and directory screens | Claude Code (Opus) |
| #74 | T34 | Engine: rule 6 | Claude Code (Opus) |
| #75 | T35 | Flow: re-check typed text | Claude Code (Opus) |
| #79 | T36 | Record that content is not clinically reviewed | Claude Code (Opus) |
| #80 | T37 | Prototype notice on advice screens | Claude Code (Opus) |
| #81 | T33 | Tips and directory content | Claude Code (Opus) |
| #83 | T38 | `reviewed_by` wording | Claude Code (Claude Opus) |
| #84 | T05 | Red flags, screening questions, not-covered card | Claude Code (Opus) |
| #85 | T06 | Fever table | Claude Code (Opus 5.5) |
| #86 | T07 | Cough or difficult breathing table | Claude Code (Claude Opus) |
| #90 | T40 | App tests pass with the bundle written | Claude Code (Claude Opus) |
| #91 | T41 | Engine: stop once an emergency card is settled | Claude Code (Claude Opus) |
| #93 | T39 | Scenario harness: emergency-band outcome card | Claude Code (Claude Opus 5.5), briefed by the orchestrator |
| #96 | T43 | Fixture scenario fix | Claude Code (Claude Opus) |
| #97 | T44 | Docs for the settled-emergency stop | Claude Code (Claude Opus) |
| #99 | T42 | Scenarios for emergency-band outcome cards | Claude Code (Claude Opus 5.5), briefed by the orchestrator; a separate agent reviewed |
| #100 | T45 | CI runs the full content bundle | Claude Code (Claude Opus), briefed by an orchestrator session; a separate agent reviewed |
| #103 | T47 | Cough table header | Claude Code with Claude Opus |
| #104 | T48 | Bundler wording; faster scenarios test | Claude Code (Claude Opus) |
| #105 | T46 | Red-flag patterns in Sinhala, Tamil and romanised | Claude Code (Anthropic), model Claude Opus |
| #108 | T49 | Scenario harness: a rule with no scenario fails | Claude Code (Claude Opus 5.5) |
| #110 | T51 | Red-flag patterns: ages in digits | Claude Code, Claude Opus 5.5 |
| #111 | T50 | Spoken-clip privacy test | Claude Code (Claude Opus 5.5) |
| #118 | T52 | Platform settings: microphone, 1990 dial, Android backup off | Claude Code (Claude Opus 5.5) |
| #119 | T54 | Fever table: a baby under 2 months, by buttons | Claude Code with Claude Opus 5.5 |
| #121 | T53 | Submission drafts: write-up, AI tool list, demo script, checklist | Claude Code (Claude Opus 5.5) |
| #125 | T55 | Red-flag patterns for a baby's age: no match for 2 months or more | Claude Code (Claude Opus 5.5); another Claude Code agent reviewed |
| #126 | T57 | The app's Sinhala and Tamil strings, as agent drafts | Claude Code, model Claude Opus 5.5 (`claude-opus-5-5`) |
| #129 | T58 | Docs catch-up after T57 and T55: review checklist, `AGENTS.md`, submission drafts | Claude Code (Claude Opus 5.5, `claude-opus-5-5`), briefed by an orchestrator session; a separate Claude Code agent reviewed |
| #132 | T59 | Lines that still said the app strings are human-translated | Claude Code (Anthropic), model Claude Opus 5.5 (`claude-opus-5-5`), briefed by an orchestrating agent session |
| #133 | T56 | Extraction scenarios for the Gemini eval | Claude Code, model Opus 5.5 (`claude-opus-5-5`) |
| #138 | T60 | Review rule: an extraction scenario's `expect` needs no source | Claude Code with Opus 5.5 (`claude-opus-5-5`), briefed by an orchestrator session; another Claude Code session reviewed |
| #140 | T62 | Gemini model: `gemini-3.5-flash-lite` at `global`, in place of the retired `gemini-2.5-flash` | Claude Code (Anthropic), model Claude Opus 5.5, briefed by an orchestrator session; a separate Claude Code session reviewed |
