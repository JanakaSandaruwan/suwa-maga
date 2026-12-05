/// Shared interfaces and models every task codes against.
///
/// Change anything in this folder only in a PR labelled `contract-change`;
/// a person reviews it. Implementations live in the folders that own them
/// (docs/workflow.md); in-memory fakes live in `test/fakes/`.
library;

export 'answer_extractor.dart';
export 'auth_service.dart';
export 'card_builder.dart';
export 'common.dart';
export 'content_bundle.dart';
export 'differential_engine.dart';
export 'language_store.dart';
export 'profile_store.dart';
export 'red_flag_matcher.dart';
export 'session_store.dart';
