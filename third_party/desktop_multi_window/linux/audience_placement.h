// NOTICE: This file was added by the OciDeck project.
// Original package: desktop_multi_window (c) 2021 Mixin, Apache License 2.0
// (see ../LICENSE). Modification notice per Apache-2.0 section 4(b);
// see ../MODIFICATIONS.md.
#pragma once

// A tiling window manager can bind a window to an output when it is mapped.
// A second fullscreen request alone cannot undo a wrong workspace assignment.
// Never reset the calling code's deadline when retrying.
class AudiencePlacement {
 public:
  enum class Action { kWait, kFullscreen, kHide, kRemap, kMove, kPlaced };

  bool awaiting_remap() const { return remap_pending_; }

  // Called every 50 ms while the window and the requested monitor still exist.
  Action Check(bool mapped, bool fullscreen, bool on_target) {
    if (remap_pending_) {
      remap_pending_ = false;
      checks_ = 0;
      return Action::kRemap;
    }
    ++checks_;
    // GTK's first sample can still describe the previous mapping. Wait for
    // stable placement before either accepting or withdrawing this window.
    const bool ready = mapped && fullscreen;
    correct_ = ready && on_target ? correct_ + 1 : 0;
    wrong_ = ready && !on_target ? wrong_ + 1 : 0;
    if (correct_) return correct_ >= 2 ? Action::kPlaced : Action::kWait;
    if (wrong_ >= 3 && !retried_) {
      retried_ = true;
      remap_pending_ = true;
      wrong_ = 0;
      return Action::kHide;
    }
    if (checks_ == 3 || checks_ == 12) return Action::kFullscreen;
    // Let an existing workspace assignment win, including on remap. Only
    // ask the compositor to move a window that is still on the wrong output.
    if (retried_ && wrong_ >= 3 && !move_requested_) {
      move_requested_ = true;
      return Action::kMove;
    }
    return Action::kWait;
  }

 private:
  int checks_ = 0;
  int correct_ = 0;
  int wrong_ = 0;
  bool retried_ = false;
  bool remap_pending_ = false;
  bool move_requested_ = false;
};
