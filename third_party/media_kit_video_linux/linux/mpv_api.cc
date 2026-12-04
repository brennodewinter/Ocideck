#include "mpv_api.h"

#include <dlfcn.h>

#include <cstdlib>

namespace {

template <typename Symbol>
void load_symbol(void* handle, const char* name, Symbol& symbol, std::string& error) {
  symbol = reinterpret_cast<Symbol>(dlsym(handle, name));
  if (!symbol && error.empty()) {
    error = std::string("Missing libmpv symbol: ") + name;
  }
}

}  // namespace

MpvApi::MpvApi() {
  // Resolve libmpv and its dependencies before Dart can call into them. A
  // mismatched host library must fail video initialization, not app startup.
  constexpr int flags = RTLD_NOW | RTLD_LOCAL;
  void* handle = nullptr;
  const char* override_path = std::getenv("LIBMPV_LIBRARY_PATH");
  if (override_path && *override_path) {
    handle = dlopen(override_path, flags);
    if (handle) library = override_path;
  }
  if (!handle) handle = dlopen(library.c_str(), flags);
  if (!handle) {
    error = dlerror();
    return;
  }

  load_symbol(handle, "mpv_set_option_string", set_option_string, error);
  load_symbol(handle, "mpv_get_property", get_property, error);
  load_symbol(handle, "mpv_free_node_contents", free_node_contents, error);
  load_symbol(handle, "mpv_render_context_create", render_context_create, error);
  load_symbol(handle, "mpv_render_context_set_update_callback", set_update_callback, error);
  load_symbol(handle, "mpv_render_context_render", render, error);
  load_symbol(handle, "mpv_render_context_free", render_context_free, error);
  if (!error.empty()) dlclose(handle);
  // Keep the successful load alive for all Flutter engines and textures.
}

const MpvApi& mpv_api() {
  static const MpvApi api;
  return api;
}
