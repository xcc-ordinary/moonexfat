// Structured bitmap errors must render readable messages.

///|
test "every bitmap error renders a readable message" {
  assert_eq(BitmapTooSmall(1, 2).message(), "bitmap has 1 bytes, needs 2")
  assert_eq(ClusterOutOfRange(1U).message(), "cluster 1 out of bitmap range")
}
