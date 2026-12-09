/// `tools/bundle`: checks the clinical content in `content/` and writes the
/// app's content bundle, `app/assets/content.json` (T1, T2, L1, D3, D4, D6,
/// V1). Run it before every app build:
///
/// ```sh
/// cd tools/bundle
/// flutter pub get                     # once
/// dart run bin/bundle.dart             # check and write; exit 1 on an error
/// dart run bin/bundle.dart --allow-incomplete   # partial content, locally
/// ```
///
/// The output is the shape in `app/lib/core/contracts/content_bundle.dart`,
/// and the bundler reads it back with the app's own `ContentBundle.fromJson`
/// before writing it. Its `content_version` is a hash of the bundle, so the
/// same content always gets the same version.
///
/// A full build needs `redflags.yaml`, `not-covered.yaml`, a pathway for
/// each C9 presentation (`fever`, `cough_breathing`), `model/model.yaml` and
/// a directory file. With `--allow-incomplete`, what isn't there yet (a
/// missing file, or an id only such a file could define) is a notice and
/// nothing is written; everything that is there is still checked. Every
/// error names the file and the place in it.
///
/// # What it reads
///
/// Text is always `{en: …, si: …, ta: …}`, every language filled in (L1).
/// Ids are lower-case letters, digits and underscores; quote any that YAML
/// would read as something else, such as `"yes"`, `"no"` or `"true"`.
/// Unknown keys are errors, so a typo never drops a field in silence.
///
/// **Warning signs and tests** are defined once, with an id and text, in a
/// `warning_signs:` or `tests:` list of a pathway, `not-covered.yaml` or (for
/// warning signs) `redflags.yaml`, and referred to by id anywhere. Their ids
/// are global.
///
/// ```yaml
/// warning_signs:
///   - id: bleeding_gums
///     text: {en: "…", si: "…", ta: "…"}
/// tests:
///   - id: full_blood_count
///     text: {en: "…", si: "…", ta: "…"}
/// ```
///
/// **`pathways/<presentation>.yaml`**, one differential table (T1), named
/// after its presentation id:
///
/// ```yaml
/// presentation: fever                # the file name
/// reviewed_by: "Not clinically reviewed: M1 prototype, drafted from …"   # required, never empty (T2)
/// show_possible_causes: false        # the possible-causes line; false when left out (D9)
/// label: {en, si, ta}                # the home screen choice
/// hint: {en, si, ta}
/// question_cap: 8                    # above the number of ask_first questions (C11)
/// warning_signs: [...]               # definitions, as above
/// tests: [...]
/// differentials:
///   - id: cause_a
///     label: {en, si, ta}            # the name the possible-causes line shows (D9)
///     must_not_miss: true            # false when left out
///     band: see_doctor_today         # emergency, see_doctor_today, see_doctor_soon, self_care
///     service: opd                   # opd or etu (cardServices); a directory row offers it
///     likely_test: full_blood_count  # a test id (D4)
///     warning_signs: [bleeding_gums] # at least one (D6)
///     applies_to: {age_bands: [under_5], sex: [female]}   # left out, or [all]: everyone
/// other_common_causes:               # optional; two at most (D9)
///   - {en, si, ta}                   # a name only, of a cause the table does not have
/// questions:
///   - id: fever_days                 # defined here: id, text, label, answers
///     text: {en, si, ta}
///     label: {en, si, ta}            # short form for the check screen
///     answers: [under_2_days, 2_to_4_days, over_4_days]  # labels from vocabulary/
///     watch_for: [bleeding_gums]     # optional, warning sign ids
///     ask_if: {vomiting: "yes"}      # optional, questions in this bank
///   - id: breathing_hard             # listed by id: a shared question
///     ask_first: true                # a screening question
/// evidence:
///   - when: {fever_days: over_4_days}   # required; every pair must hold
///     supports: [cause_a]
///     rules_out: [cause_c]
/// ```
///
/// **The possible-causes line (D9)** shows names and nothing else: a cause's
/// `label`, and the pathway's `other_common_causes`. They are the only text
/// that may name a condition (D3), and the rest of the banned-terms scan
/// still applies to them.
///
/// - A `label` is the name of the disease, in plain words. Two causes that
///   are one disease to the patient (the same illness at different stages or
///   in different patients) take the same label, written the same in en, si
///   and ta, and the line shows that name once. Two labels that read the same
///   in one language and not in all three are an error, so two names on the
///   line never look alike.
/// - `other_common_causes` are common causes of the same complaint that the
///   table does not test for. Each is a name: no id, band, service or test,
///   no question asks about it and no evidence row names it, so it changes
///   no question and no other part of a card. The line shows them after the
///   table's names, to three names in all, and never without a name from
///   the table. A name here that a cause already has, in any language, is
///   an error. Above each, write its source in a comment: document, year
///   and section.
/// - `show_possible_causes: true` is an error where no card could show two
///   names: for every age band and sex, the causes outside the emergency
///   band share one name and there is no other common cause to add.
///
/// **`redflags.yaml`**: `reviewed_by`; optional `warning_signs` (definitions,
/// for `watch_for`); `questions`, the shared questions (id, text, label,
/// answers, watch_for), which a presentation brings in by listing the id,
/// with its own `ask_first` and `ask_if`; and `rules`:
///
/// ```yaml
/// rules:
///   - id: rf_bleeding
///     reason: {en, si, ta}           # shown on the emergency card
///     when: {bleeding: "yes"}        # any question in the bundle
///     patterns:                      # en, si, ta and romanised, or a warning (R3)
///       en: ["bleeding gums"]
///     age_bands: [under_5]           # left out, or [all]: every band
/// ```
///
/// **`not-covered.yaml`**: `reviewed_by`, `band`, `service` (as for a
/// cause), an optional `likely_test` (a test id, with `tests` definitions if
/// needed), and `warning_signs`: definitions, all shown on the card, at
/// least one (C10, D6).
///
/// **`vocabulary/*.yaml`**: a label and optional synonyms for every answer
/// value, each value defined once; `common.yaml` holds the shared ones.
///
/// ```yaml
/// answers:
///   "yes":
///     label: {en: "Yes", si: "…", ta: "…"}
///     synonyms: {en: [yeah], romanised: [ow, aam]}   # en, si, ta, romanised
/// ```
///
/// **`tips/<topic>.yaml`**: `topic` (the file name), `label`, and `tips`,
/// each with `id`, `title`, `summary`, optional `body`, `source` and
/// `published` (YYYY-MM-DD).
///
/// **`directory/<district>.csv`**, one file per district: columns `id`,
/// `name_en`, `name_si`, `name_ta`, `service_types` (separated by `;`, e.g.
/// `opd;etu`), `clinic_days_*`, `hours_*`, `services_*`, `bring_*` (each in
/// en, si and ta), `free` and `synthetic` (`true` or `false`), `last_updated`
/// (YYYY-MM-DD), an optional `maps_url` (https), and optional `lat` and
/// `lng` (decimal degrees, both or neither, inside Sri Lanka) by which the
/// app puts the nearest place first (#215). Emergency units have the service
/// type `etu`.
///
/// **`model/model.yaml`**: copied unchanged into the bundle's `model`; it
/// needs `version`, `prompt` and `response_schema`.
///
/// **`banned-terms.yaml`**: the terms card text must not contain (D3); its
/// header says what is scanned for what. Its five lists are also copied into
/// the bundle's `banned_terms`, terms and patterns as written, so the app can
/// scan a Gemini-written table with the same lists before it shows a word of
/// it (#161, #167): `app/lib/main.dart` (`tableGeneratorFor`) says which list
/// scans which of its texts.
library;

export 'src/banned_terms.dart' show BannedKind, BannedTerms, Scan;
export 'src/builder.dart'
    show
        BundleResult,
        buildBundle,
        c9Presentations,
        cardServices,
        contentVersion,
        emergencyService;
export 'src/cli.dart' show findRepoRoot, runBundle, usage;
export 'src/csv.dart' show parseCsv;
export 'src/report.dart';
export 'src/sources.dart' show plain, readContent;
