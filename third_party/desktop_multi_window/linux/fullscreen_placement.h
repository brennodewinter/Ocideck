// NOTICE: This file was added by the OciDeck project.
// Original package: desktop_multi_window (c) 2021 Mixin, Apache License 2.0
// (see ../LICENSE). Modification notice per Apache-2.0 section 4(b);
// see ../MODIFICATIONS.md.
#pragma once

// A tiling window manager can bind a window to an output when it is mapped.
// A second fullscreen request alone cannot undo a wrong workspace assignment.
// Never reset the calling code's deadline when retrying.
class FullscreenPlacement {
 public:
  enum class Role { kAudience, kPresenter };
  enum class Action { kWait, kFullscreen, kHide, kRemap, kMove, kPlaced };

  explicit FullscreenPlacement(Role role = Role::kAudience) : role_(role) {}

  bool awaiting_remap() const { return remap_pending_; }
  bool presenter() const { return role_ == Role::kPresenter; }

  // Called every 50 ms while the window and the requested monitor still exist.
  Action Check(bool mapped, bool fullscreen, bool on_target) {
    if (remap_pending_) {
      remap_pending_ = false;
      checks_ = 0;
      return Action::kRemap;
    }
    // GTK's first sample can still describe the previous mapping. Wait for
    // stable placement before either accepting or withdrawing this window.
    const bool ready = mapped && fullscreen;
    correct_ = ready && on_target ? correct_ + 1 : 0;
    wrong_ = ready && !on_target ? wrong_ + 1 : 0;
    if (!presenter()) ++checks_;
    if (correct_) return correct_ >= 2 ? Action::kPlaced : Action::kWait;
    if (presenter()) return CheckPresenter(mapped, on_target);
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
  // The audience already covers the old workspace. Requesting fullscreen
  // there would displace it. Move first and never hide the presenter.
  Action CheckPresenter(bool mapped, bool on_target) {
    if (!mapped) return Action::kWait;
    if (!on_target) {
      if (move_requested_) return Action::kWait;
      move_requested_ = true;
      return Action::kMove;
    }
    ++checks_;
    if (checks_ == 1 || checks_ == 3 || checks_ == 12) return Action::kFullscreen;
    return Action::kWait;
  }

  Role role_;
  int checks_ = 0;
  int correct_ = 0;
  int wrong_ = 0;
  bool retried_ = false;
  bool remap_pending_ = false;
  bool move_requested_ = false;
};
