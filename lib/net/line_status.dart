/// Whether the shared-table line is up. Production should also probe the
/// radio; this flag is enough to prove airplane fallback without bricking
/// solo or pass-and-play.
class LineStatus {
  LineStatus({this.up = true});

  bool up;
}
