#ifndef PACKAGES_FLUTTER_WEBRTC_LINUX_TASK_RUNNER_LINUX_H_
#define PACKAGES_FLUTTER_WEBRTC_LINUX_TASK_RUNNER_LINUX_H_

#include <memory>
#include <mutex>
#include <queue>
#include "task_runner.h"

namespace flutter_webrtc_plugin {

class TaskRunnerLinux : public TaskRunner {
 public:
  TaskRunnerLinux() = default;
  ~TaskRunnerLinux() override;

  // TaskRunner implementation.
  void EnqueueTask(TaskClosure task) override;

 private:
  struct State {
    std::mutex mutex;
    std::queue<TaskClosure> tasks;
    bool scheduled = false;
    bool stopped = false;
  };
  const std::shared_ptr<State> state_ = std::make_shared<State>();
};

}  // namespace flutter_webrtc_plugin

#endif  // PACKAGES_FLUTTER_WEBRTC_LINUX_TASK_RUNNER_LINUX_H_