// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once
#include <cstdlib>
#include <filesystem>
#include <random>
#include <string>

namespace ds::test {

inline std::string temp_dir(const char* prefix) {
  namespace fs = std::filesystem;
  const auto root = fs::temp_directory_path();
  std::random_device random;
  for (int tries = 0; tries < 64; ++tries) {
    auto dir = root / (std::string(prefix) + std::to_string(random()));
    std::error_code ec;
    if (fs::create_directory(dir, ec)) return dir.u8string();
    if (ec) break;
  }
  std::abort();
}

} // namespace ds::test
