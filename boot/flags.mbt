// VolumeFlags decoding (spec section 3.1.12).

///|
/// Decoded VolumeFlags bit field of the Main Boot Sector.
#derive(Eq, @debug.Debug)
pub struct VolumeFlagsInfo {
  /// 1 or 2: which FAT is active (TexFAT; plain exFAT always uses 1).
  active_fat : Int
  /// VolumeDirty: 1 means the volume was not cleanly unmounted.
  volume_dirty : Bool
  /// MediaFailure: 1 means the medium reported I/O failures.
  media_failure : Bool
}

///|
/// Decode the 16-bit VolumeFlags field: bit 0 ActiveFat, bit 1
/// VolumeDirty, bit 2 MediaFailure; remaining bits are reserved.
pub fn decode_volume_flags(flags : Int) -> VolumeFlagsInfo {
  {
    active_fat: if (flags & 1) == 0 { 1 } else { 2 },
    volume_dirty: (flags & 2) != 0,
    media_failure: (flags & 4) != 0,
  }
}