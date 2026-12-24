///|
/// Human-readable rendering of a FAT entry, so callers can print or log
/// `fat.entry(n)` directly instead of matching on every variant.
pub impl Show for FatEntry with fn to_string(self) {
  match self {
    Free => "Free"
    Next(c) => "Next(\{c})"
    Bad => "Bad"
    MediaDescriptor => "MediaDescriptor"
    EndOfChain => "EndOfChain"
    Reserved(v) => "Reserved(0x\{v.to_string(radix=16)})"
  }
}
