#ifndef OCIDECK_MEDIA_KIT_MPV_API_H_
#define OCIDECK_MEDIA_KIT_MPV_API_H_

#include <mpv/client.h>
#include <mpv/render.h>

#include <string>

struct MpvApi {
  MpvApi();

  std::string library = "libmpv.so.2";
  std::string error;
  decltype(&mpv_set_option_string) set_option_string = nullptr;
  decltype(&mpv_get_property) get_property = nullptr;
  decltype(&mpv_free_node_contents) free_node_contents = nullptr;
  decltype(&mpv_render_context_create) render_context_create = nullptr;
  decltype(&mpv_render_context_set_update_callback) set_update_callback = nullptr;
  decltype(&mpv_render_context_render) render = nullptr;
  decltype(&mpv_render_context_free) render_context_free = nullptr;
};

const MpvApi& mpv_api();

#endif  // OCIDECK_MEDIA_KIT_MPV_API_H_
