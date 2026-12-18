#include "pc_settings_store.h"
#include <cassert>
#include <unistd.h>
using namespace outrun::pc_menu;

int main() {
  const auto path = std::filesystem::temp_directory_path() /
                    ("mac-filter-" + std::to_string(getpid()) + ".toml");
  for (unsigned scale = 0; scale < 3; ++scale) {
    for (unsigned filter = 0; filter < 4; ++filter) {
      auto initial = DefaultSettings();
      initial[0] = 0;
      SettingsSession session(initial);
      session.Stage(0, 1);
      session.Stage(4, filter);
      session.Stage(1, scale);
      const bool conflict = scale != 0 && filter == 3;
      assert(session.ResolveMetalFXConflict() == conflict);
      assert(session.Read(4) == initial[4]);
      std::string error;
      assert(session.Accept(path, error));
      auto result = LoadSettings(path);
      assert(result && result->at(1) == scale && result->at(4) == (conflict ? 0 : filter));
      std::filesystem::remove(path);
    }
  }
}
