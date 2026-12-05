/// The Gemini model behind answer extraction, used by the app and by
/// `tools/eval`. Confirm it with the spoken Sinhala test (T11, L8) and
/// `tools/eval` before the demo.
const geminiModel = 'gemini-2.5-flash';

/// The Vertex AI location nearest Sri Lanka that offers [geminiModel]
/// (docs/architecture.md, Deployment).
const vertexLocation = 'asia-south1';
