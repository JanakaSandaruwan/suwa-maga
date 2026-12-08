/// The Gemini model behind answer extraction, used by the app and by
/// `tools/eval`: the one place that names it.
///
/// Chosen by Janaka on 8 Dec 2026 (comment on #136) to replace
/// `gemini-2.5-flash`, which Google's model lifecycle page gives a retirement
/// date of 20 October 2026. No call has confirmed it: run `tools/eval` and
/// the spoken Sinhala test (T11, L8) before the demo.
///
/// The fallback, if agreement is poor on the first eval, is
/// `gemini-3.8-flash`. It is not a one-line switch: its lowest thinking
/// level is `LOW`, not `MINIMAL`, so [geminiThinkingLevel] changes with it.
/// Google's pages, read on 8 Dec 2026, list it pay-as-you-go at `global`,
/// so [vertexLocation] can stay; they do not list it in `asia-south1`.
///
/// No temperature is sent. Gemini 3 models ignore a custom temperature,
/// top-P or top-K, and Google's guidance is to leave them out. So a run can
/// no longer be pinned to repeat exactly: the same words may map to
/// different ids from one call to the next, and `tools/eval` results may
/// differ between runs. C5 does not rest on sampling: the response schema
/// makes each question an enum of its answer values, and the app checks
/// every returned pair against the bank. T4 concerns the engine: the same
/// answers still give the same questions and the same card.
const geminiModel = 'gemini-3.5-flash-lite';

/// Where the model is called: Google's `global` location, chosen by Janaka
/// on 8 Dec 2026 (comment on #136; docs/architecture.md, Deployment).
///
/// With `global`, Google gives no guarantee of where the text is processed:
/// a patient's words may be processed in any Google Cloud location. What
/// reaches the model is unchanged (X1, X2).
///
/// `asia-south1` (Mumbai), the location until then, is not used: Google
/// does not offer [geminiModel] pay-as-you-go there, and processing in
/// Mumbai needs purchased throughput. Pay-as-you-go is listed only at
/// `global`, `us` and `eu`. `us` or `eu` keep processing inside that
/// jurisdiction; either would also need the multi-region endpoint in
/// `tools/eval/lib/vertex_transport.dart`, which builds only a regional
/// host or the global one.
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
const geminiThinkingLevel = 'MINIMAL';
