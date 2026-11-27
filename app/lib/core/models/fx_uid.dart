/// FX UID: `FX-` + 8 chars, no ambiguous 0/O/1/I/L.
/// Generated server-side only (Cloud Function). See DECISIONS.md.
/// Client-side generation is NOT allowed — this class only validates
/// the format for display / search input.
class FxUid {
  static const String prefix = 'FX-';
  static final RegExp _pattern = RegExp(r'^FX-[2-9A-HJ-NP-Z]{8}$');

  static bool isValid(String value) => _pattern.hasMatch(value.trim());
}
