/// Every screen's path. Change only in a `contract-change` PR.
abstract final class Routes {
  static const language = '/language';
  static const signIn = '/sign-in';
  static const profile = '/profile';
  static const home = '/';
  static const question = '/question';
  static const check = '/check';
  static const outcome = '/outcome';
  static const emergency = '/emergency';
  static const tips = '/tips';
  static const directory = '/directory';

  static const all = [
    language,
    signIn,
    profile,
    home,
    question,
    check,
    outcome,
    emergency,
    tips,
    directory,
  ];
}
