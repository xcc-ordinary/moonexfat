// Black-box acceptance tests. This package deliberately imports moonexfat
// the way an external consumer does — published API only, no whitebox
// access — so any regression in a public signature or in documented
// behaviour fails the build here, exactly as it would for a user of the
// package on mooncakes.

///|
/// One-line volume summary assembled from the public API alone.
pub fn summarize(vol : @volume.Volume) -> String {
  let r = vol.verify()
  let u = vol.usage()
  "\{vol.label.unwrap_or("(unlabeled)")}: \{r.files} files, \{r.dirs} dirs, " +
  "\{u.allocated_clusters}/\{u.total_clusters} clusters allocated"
}
