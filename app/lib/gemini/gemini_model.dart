/// The Gemini model behind answer extraction, used by the app and by
/// `tools/eval`: the one place that names it. A table request goes to
/// another, [geminiTableModel].
///
/// A report request (`RequestBuilder.buildReport`, #164) goes to this model
/// too, at [geminiThinkingLevel]: the model stays Janaka's choice, as #164
/// records it. In the first measurement of the reading (8 Dec 2026, #164;
/// the coordinating session's calls, and no coding agent's) it read all
/// eight values of two made-up reports as written, in 2.8 and 6.2 seconds.
/// Those two calls used a shorter prompt and a free-text unit, and the
/// report of them does not give their thinking level: nothing has been sent
/// with the prompt and schema the app now builds.
///
/// Chosen by Janaka on 8 Dec 2026 (comment on #136) to replace
/// `gemini-2.5-flash`, which Google's model lifecycle page gives a retirement
/// date of 20 October 2026.
///
/// What calls have shown, as of 8 Dec 2026: a one-line test call to this
/// model at `global` answered, and one to `gemini-2.5-flash` returned 404
/// (#4). No call from the app or from `tools/eval` has been made, so nothing
/// shows that the model takes this request and schema, or how well it maps
/// Sinhala, Tamil, romanised or spoken answers. `tools/eval` and the spoken
/// Sinhala test (T11, L8) are still to run, before the demo.
///
/// The fallback, if agreement is poor on the first eval, is
/// `gemini-3.8-flash`. It is not a one-line switch: its lowest thinking
/// level is `LOW`, not `MINIMAL`, so [geminiThinkingLevel] changes with it.
/// Google's pages, read on 8 Dec 2026, list it pay-as-you-go at `global`,
/// so [vertexLocation] can stay; they do not list it in `asia-south1`.
///
/// No temperature is sent. Google's page for `gemini-3.5-flash-lite` says
/// that model ignores a custom temperature, top-K or top-P, and Google's
/// Gemini 3 guide says to keep the temperature at its default. So a run can
/// no longer be pinned to repeat exactly: the same words may map to
/// different ids from one call to the next, and `tools/eval` results may
/// differ between runs. The pages do not say that `gemini-3.8-flash`, the
/// fallback, ignores a custom value.
///
/// C5 does not rest on sampling: the response schema makes each question an
/// enum of its answer values, and the app checks every returned pair against
/// the bank. T4 concerns the engine: the same answers still give the same
/// questions and the same card.
const geminiModel = 'gemini-3.5-flash-lite';

/// Where the model is called: Google's `global` location, chosen by Janaka
/// on 8 Dec 2026 (comment on #136; docs/architecture.md, Deployment).
///
/// With `global`, Google gives no guarantee of where the text is processed:
/// a patient's words may be processed in any Google Cloud location. What
/// reaches the model is unchanged (X1, X2).
///
/// `asia-south1` (Mumbai), the location until then, is not used. Google's
/// pages do not list [geminiModel] pay-as-you-go there: they list it
/// pay-as-you-go only at `global`, `us` and `eu`, and say that processing
/// kept in a region outside the US and EU needs purchased throughput. A
/// one-line test call to the model at `asia-south1` did answer on 8 Dec 2026
/// (#4). That answer does not show where the text was processed, so it
/// changes nothing about `global`.
///
/// `us` or `eu` keep processing inside that jurisdiction; either would also
/// need the multi-region endpoint in `tools/eval/lib/vertex_transport.dart`,
/// which builds only a regional host or the global one.
///
/// Read on 8 Dec 2026, under https://docs.cloud.google.com/gemini/platform/:
/// `models/gemini/3-5-flash-lite` (Supported regions),
/// `resources/data-residency` and `resources/locations`.
const vertexLocation = 'global';

/// The lowest thinking level [geminiModel] takes, and its default: mapping
/// words onto listed ids needs no more, and every second counts against the
/// flow's timeout. Gemini 3 models take a level where Gemini 2.5 took a
/// thinking budget; a request with both is an error.
///
/// This is the value of `generationConfig.thinkingConfig.thinkingLevel` in
/// the request body `tools/eval` posts; the app's transport sends the same
/// level through the SDK. Measure a change with `tools/eval`.
///
/// An extraction request's level only: a table request has its own,
/// [geminiTableThinkingLevel].
const geminiThinkingLevel = 'MINIMAL';

/// The model a table request goes to: the request in which Gemini writes a
/// differential table (`RequestBuilder.buildTable`). Not [geminiModel], which
/// stays the model of answer extraction, as Janaka chose (#136).
///
/// The orchestrator's choice on 8 Dec 2026 (#174), as the recommended option
/// after the first measurement of the table request, and not a person's. If
/// Janaka says otherwise it is two constants, this one and
/// [geminiTableThinkingLevel].
///
/// **The measurement, as #161 reports it.** Made on 8 Dec 2026 by the
/// coordinating session, from its own session, and not by any coding agent.
/// The request was the table request as it then was on `main`, sent to
/// Vertex AI at [vertexLocation]: five problems, each typed in the language
/// of the request, for a woman of 18 to 64. Sinhala replies accepted by
/// `parseGeneratedTable`, with no banned list:
///
/// - `gemini-3.5-flash-lite` at `MINIMAL`, what `main` then sent: 4 of 15;
/// - `gemini-3.5-flash-lite` at `LOW`: 4 of 10;
/// - `gemini-3.5-flash-lite` at `HIGH`: 8 of 10;
/// - `gemini-3.8-flash` at `LOW`: 9 of 9, and one more call was refused for
///   quota (HTTP 429).
///
/// At this model and level a tree took about 12 seconds (12.4 at the
/// median) and 35.6 at the most, and an accepted one had 4 to 5 causes and 4
/// to 5 questions. At what `main` sent, a reply took 3.6 seconds at the
/// median and an accepted Sinhala tree had 2 questions.
///
/// **What it does not show.** "Accepted" means the right script and the right
/// shape, and no more: nobody who reads Sinhala or Tamil has read the
/// replies, so nothing shows that they read well or are true. The samples
/// are small, 9 to 15 replies a setting. Tamil and English were not tried at
/// this model and level. The prompt has changed since (#174): neither the
/// new prompt nor a second try has been measured.
const geminiTableModel = 'gemini-3.8-flash';

/// The thinking level of a table request, and the lowest [geminiTableModel]
/// takes: in the measurement above it refused `MINIMAL` with HTTP 400, so a
/// table request cannot share [geminiThinkingLevel].
///
/// This is the value of `generationConfig.thinkingConfig.thinkingLevel` in
/// the body of a table request (`GeminiRequest.toJson`); the app's transport
/// sends the same level through the SDK.
const geminiTableThinkingLevel = 'LOW';
