//
//  Generated file. Do not edit.
//

// clang-format off

#include "generated_plugin_registrant.h"

#include <autocut_engine_native/autocut_engine_native_plugin_c_api.h>
#include <desktop_drop/desktop_drop_plugin.h>

void RegisterPlugins(flutter::PluginRegistry* registry) {
  AutocutEngineNativePluginCApiRegisterWithRegistrar(
      registry->GetRegistrarForPlugin("AutocutEngineNativePluginCApi"));
  DesktopDropPluginRegisterWithRegistrar(
      registry->GetRegistrarForPlugin("DesktopDropPlugin"));
}
