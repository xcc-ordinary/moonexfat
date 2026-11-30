// Volume capacity statistics from the allocation bitmap.

///|
/// Cluster-level capacity report. Byte figures use the cluster size, so
/// they describe allocation, not the sum of file lengths (slack included).
#derive(Debug, Eq)
pub struct UsageReport {
  cluster_size : Int64
  total_clusters : Int64
  allocated_clusters : Int64
  free_clusters : Int64
  total_bytes : Int64
  allocated_bytes : Int64
  free_bytes : Int64
}

///|
/// Capacity statistics: total / allocated / free clusters and bytes,
/// straight from the boot geometry and the allocation bitmap.
pub fn Volume::usage(self : Volume) -> UsageReport {
  let cs = self.boot.cluster_size().to_int64()
  let total = self.boot.cluster_count.to_int64()
  let alloc = self.bitmap.allocated_count().to_int64()
  {
    cluster_size: cs,
    total_clusters: total,
    allocated_clusters: alloc,
    free_clusters: total - alloc,
    total_bytes: total * cs,
    allocated_bytes: alloc * cs,
    free_bytes: (total - alloc) * cs,
  }
}