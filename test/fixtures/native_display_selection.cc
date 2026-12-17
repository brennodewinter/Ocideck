#include "../../third_party/desktop_multi_window/display_selection.h"
#include "../../third_party/desktop_multi_window/linux/fullscreen_placement.h"
#include "../../third_party/desktop_multi_window/linux/sway_window_move.h"
#include <cassert>
#include <cstring>

static void TestSwayWindowMove() {
  const auto message = SwayWindowMove(4194579, 3147, "HDMI-A-1");
  assert(message.substr(0, 6) == "i3-ipc");
  uint32_t header[2];
  std::memcpy(header, message.data() + 6, sizeof(header));
  assert(header[0] == message.size() - 14);
  assert(header[1] == 0);
  assert(message.substr(14) ==
         "[id=4194579 pid=3147] move container to output HDMI-A-1");
  assert(!SwayWindowMove(1, 2, "eDP-1").empty());
  assert(SwayWindowMove(0, 2, "DP-1").empty());
  assert(SwayWindowMove(1, 0, "DP-1").empty());
  for (const char* invalid : {"", "right", "current", "DP-1,kill", "DP-1;exit",
                              "DP-1\n", "$output-1", "DP-1 DP-2"}) {
    assert(SwayWindowMove(1, 2, invalid).empty());
  }
}

static void TestFullscreenPlacement() {
  using Action = FullscreenPlacement::Action;
  FullscreenPlacement routed;
  assert(routed.Check(false, true, true) == Action::kWait);
  assert(routed.Check(true, true, false) == Action::kWait);
  assert(routed.Check(true, true, true) == Action::kWait);
  assert(routed.Check(true, true, false) == Action::kWait);
  assert(routed.Check(true, true, true) == Action::kWait);
  assert(routed.Check(true, true, true) == Action::kPlaced);

  // Sway initially made the audience fullscreen on the presenter's output.
  FullscreenPlacement wrong;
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

  // Only a stable, wrong remap warrants one targeted move. A request
  // must never count as confirmation, even with a late first good sample.
  auto moved = refused;
  assert(moved.Check(true, false, false) == Action::kWait);
  assert(moved.Check(true, true, false) == Action::kWait);
  assert(moved.Check(true, true, false) == Action::kFullscreen);
  assert(moved.Check(true, true, false) == Action::kMove);
  assert(moved.Check(true, true, true) == Action::kWait);
  assert(moved.Check(true, true, true) == Action::kPlaced);

  // A persistent compositor policy must not cause repeated moves or remaps.
  for (int tick = 1; tick <= 36; ++tick) {
    const auto action = refused.Check(true, true, false);
    if (tick == 4) {
      assert(action == Action::kMove);
    } else {
      assert(action == (tick == 3 || tick == 12 ? Action::kFullscreen
                                                : Action::kWait));
    }
  }
  FullscreenPlacement missed;
  assert(missed.Check(false, false, false) == Action::kWait);
  assert(missed.Check(true, false, true) == Action::kWait);
  assert(missed.Check(true, false, true) == Action::kFullscreen);
  assert(missed.Check(true, true, true) == Action::kWait);
  assert(missed.Check(true, true, true) == Action::kPlaced);

  FullscreenPlacement slow;
  assert(slow.Check(false, false, false) == Action::kWait);
  assert(slow.Check(false, false, false) == Action::kWait);
  assert(slow.Check(true, true, false) == Action::kFullscreen);
  assert(slow.Check(true, true, false) == Action::kWait);
  assert(slow.Check(true, true, false) == Action::kHide);
}

static void TestPresenterSwap() {
  using Action = FullscreenPlacement::Action;
  FullscreenPlacement presenter(FullscreenPlacement::Role::kPresenter);
  assert(presenter.Check(false, false, false) == Action::kWait);
  assert(presenter.Check(true, false, false) == Action::kMove);

  // A refused move cannot hide the editor or displace the audience.
  auto refused = presenter;
  for (int tick = 0; tick < 40; ++tick) {
    assert(refused.Check(true, tick % 2 == 0, false) == Action::kWait);
  }
  assert(presenter.Check(true, false, true) == Action::kFullscreen);
  assert(presenter.Check(true, true, true) == Action::kWait);
  assert(presenter.Check(true, true, false) == Action::kWait);
  assert(presenter.Check(true, true, true) == Action::kWait);
  assert(presenter.Check(true, true, true) == Action::kPlaced);
}

int main() {
  TestFullscreenPlacement();
  TestSwayWindowMove();
  TestPresenterSwap();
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
