/// The Gemini model behind answer extraction, used by the app and by
/// `tools/eval`. Confirm it with the spoken Sinhala test (T11, L8) and
/// `tools/eval` before the demo.
const geminiModel = 'gemini-2.5-flash';

/// The Vertex AI location nearest Sri Lanka that offers [geminiModel]
/// (docs/architecture.md, Deployment).
const vertexLocation = 'asia-south1';

/// Extraction picks ids from a fixed list: no sampling, so the same answer
/// gets the same ids as far as the model allows, and `tools/eval` results
/// repeat. Gemini 2.5 honours it; Gemini 3 models ignore it.
const geminiTemperature = 0.0;

/// No thinking: mapping words onto listed ids needs none, and every second
/// counts against the flow's timeout. A Gemini 3 model takes a thinking level
/// instead; change this with the model, and measure with `tools/eval`.
const geminiThinkingBudget = 0;
