#include "task_runner_linux.h"

#include <glib.h>

namespace flutter_webrtc_plugin {

TaskRunnerLinux::~TaskRunnerLinux() {
  std::queue<TaskClosure> discarded;
  std::lock_guard<std::mutex> lock(state_->mutex);
  state_->stopped = true;
  discarded.swap(state_->tasks);
}

void TaskRunnerLinux::EnqueueTask(TaskClosure task) {
  {
    std::lock_guard<std::mutex> lock(state_->mutex);
    state_->tasks.push(std::move(task));
    if (state_->scheduled) return;
    state_->scheduled = true;
  }

  using Pending = std::weak_ptr<State>;
  g_main_context_invoke_full(
      g_main_context_default(), G_PRIORITY_DEFAULT,
      [](gpointer data) -> gboolean {
        const auto state = static_cast<Pending*>(data)->lock();
        if (!state) return G_SOURCE_REMOVE;
        for (;;) {
          TaskClosure next;
          {
            std::lock_guard<std::mutex> lock(state->mutex);
            if (state->stopped || state->tasks.empty()) {
              state->scheduled = false;
              return G_SOURCE_REMOVE;
            }
            next = std::move(state->tasks.front());
            state->tasks.pop();
          }
          next();
        }
      },
      new Pending(state_),
      [](gpointer data) { delete static_cast<Pending*>(data); });
}

}  // namespace flutter_webrtc_plugin
