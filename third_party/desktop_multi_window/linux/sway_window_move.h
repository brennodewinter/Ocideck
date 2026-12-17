// NOTICE: This file was added by the OciDeck project.
// Original package: desktop_multi_window (c) 2021 Mixin, Apache License 2.0
// (see ../LICENSE). Modification notice per Apache-2.0 section 4(b);
// see ../MODIFICATIONS.md.
#pragma once

#include <cstdint>
#include <string>

// Sway parses its own command language. Accept only a single connector
// name, never separators, variables, or relative targets such as "right".
inline std::string SwayWindowMove(uint32_t xid, int pid,
                                  const std::string& output) {
  constexpr char kConnectorChars[] =
      "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_";
  if (!xid || pid <= 0 || output.size() > 128 ||
      output.find('-') == std::string::npos ||
      output.find_first_not_of(kConnectorChars) != std::string::npos) {
    return {};
  }
  // Both criteria are required. The role alone can match another instance.
  const std::string command = "[id=" + std::to_string(xid) + " pid=" +
      std::to_string(pid) + "] move container to output " + output;
  // sway-ipc(7): magic, payload size and RUN_COMMAND in native byte order.
  const uint32_t header[] = {static_cast<uint32_t>(command.size()), 0};
  std::string message = "i3-ipc";
  message.append(reinterpret_cast<const char*>(header), sizeof(header));
  return message + command;
}
