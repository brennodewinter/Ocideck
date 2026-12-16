#include "../../third_party/desktop_multi_window/display_selection.h"
#include "../../third_party/desktop_multi_window/linux/audience_placement.h"
#include <cassert>

static void TestAudiencePlacement() {
  using Action = AudiencePlacement::Action;
  AudiencePlacement routed;
  assert(routed.Check(false, true, true) == Action::kWait);
  assert(routed.Check(true, true, false) == Action::kWait);
  assert(routed.Check(true, true, true) == Action::kWait);
  assert(routed.Check(true, true, false) == Action::kWait);
  assert(routed.Check(true, true, true) == Action::kWait);
  assert(routed.Check(true, true, true) == Action::kPlaced);

  // Sway initially made the audience fullscreen on the presenter's output.
  AudiencePlacement wrong;
  assert(wrong.Check(true, true, false) == Action::kWait);
  assert(wrong.Check(true, true, false) == Action::kWait);
  assert(wrong.Check(true, true, false) == Action::kHide);
  assert(wrong.awaiting_remap());
  assert(wrong.Check(false, false, false) == Action::kRemap);
  assert(!wrong.awaiting_remap());
  auto refused = wrong;
  assert(wrong.Check(true, true, true) == Action::kWait);
  assert(wrong.Check(false, false, false) == Action::kWait);
  assert(wrong.Check(true, true, true) == Action::kWait);
  assert(wrong.Check(true, true, true) == Action::kPlaced);

  // A persistent compositor policy must not cause repeated hide/show cycles.
  for (int tick = 1; tick <= 36; ++tick) {
    const auto action = refused.Check(true, true, false);
    assert(action == (tick == 3 || tick == 12 ? Action::kFullscreen
                                             : Action::kWait));
  }
  AudiencePlacement missed;
  assert(missed.Check(false, false, false) == Action::kWait);
  assert(missed.Check(true, false, true) == Action::kWait);
  assert(missed.Check(true, false, true) == Action::kFullscreen);
  assert(missed.Check(true, true, true) == Action::kWait);
  assert(missed.Check(true, true, true) == Action::kPlaced);

  AudiencePlacement slow;
  assert(slow.Check(false, false, false) == Action::kWait);
  assert(slow.Check(false, false, false) == Action::kWait);
  assert(slow.Check(true, true, false) == Action::kFullscreen);
  assert(slow.Check(true, true, false) == Action::kWait);
  assert(slow.Check(true, true, false) == Action::kHide);
}

int main() {
  TestAudiencePlacement();
  assert(FindAudienceDisplay({}, "a", "b") == -1);
  assert(FindAudienceDisplay({"a"}, "a", "b") == -1);
  assert(FindAudienceDisplay({"a", "c"}, "a", "b") == -1);
  assert(FindAudienceDisplay({"b", "c"}, "a", "b") == -1);
  assert(FindAudienceDisplay({"a", "b"}, "a", "a") == -1);
  assert(FindAudienceDisplay({"a", "b", "b"}, "a", "b") == -1);
  assert(FindAudienceDisplay({"a", "b"}, "", "b") == -1);
  assert(FindAudienceDisplay({"a", "b"}, "a", "") == -1);
  assert(FindAudienceDisplay({"a", "b"}, "a", "b") == 1);
  assert(FindAudienceDisplay({"b", "a"}, "a", "b") == 0);
  assert(FindAudienceDisplay({"c", "b", "a"}, "a", "b") == 1);
}
