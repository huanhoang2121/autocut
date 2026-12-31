// The GPU backend of this platform: Direct3D 11 on Windows, Metal on Apple.
// Both offer the same classes; AC_HAVE_GPU (CMakeLists.txt) tells whether
// there is one.
#pragma once

#if defined(AC_HAVE_GPU)

#include "autocut_engine.h"

#if defined(_WIN32)
#include "gfx/d3d11_compositor.h"
#elif defined(__APPLE__)
#include "gfx/metal_compositor.h"
#endif

namespace ac::gfx {

#if defined(_WIN32)
using GpuContext = D3D11Context;
inline constexpr int32_t kNativeOutput = AC_OUTPUT_WIN_DXGI_SHARED;
// Preview frames in flight: one shown, one held by the host, one being drawn.
inline constexpr int kPreviewFrames = 3;
// Releases what Objective-C calls leave behind; nothing on Windows.
struct AutoreleaseScope {
  AutoreleaseScope() {}  // user-provided: no "unused variable"
};
#elif defined(__APPLE__)
using GpuContext = MetalContext;
inline constexpr int32_t kNativeOutput = AC_OUTPUT_APPLE_PIXEL_BUFFER;
// Flutter reads a pixel buffer until it has the next one: it holds two.
inline constexpr int kPreviewFrames = 4;
#endif

}  // namespace ac::gfx

#endif
