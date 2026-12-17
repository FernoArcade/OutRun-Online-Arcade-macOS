#pragma once
#include <atomic>
#include <cstdint>
namespace outrun::macfx {
inline std::atomic<bool> enabled{false};
// Caller serializes calls. Only overwrite packed BGRA after a successful GPU pass.
bool upscale(uint8_t* pixels, unsigned width, unsigned height);
}
