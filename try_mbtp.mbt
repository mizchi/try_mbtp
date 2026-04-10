// Main package file for your library code.
// Put public APIs and shared helpers here.
// Keep blocks small and focused for easy refactors.

// in later releases

///|
pub fn abs(
  x : Int,
) -> Int where {
  proof_ensure: result => result >= 0,
  proof_ensure: result => result == x || result == -x,
} {
  if x >= 0 {
    x
  } else {
    -x
  }
}
