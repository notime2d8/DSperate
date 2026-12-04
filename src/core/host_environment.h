// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once

#include <cstdlib>

namespace ds {

inline int set_host_env(const char* name, const char* value, bool overwrite = true) {
#if defined(_WIN32)
  if (!overwrite && std::getenv(name)) return 0;
  return _putenv_s(name, value ? value : "");
#else
  return value ? setenv(name, value, overwrite) : unsetenv(name);
#endif
}

} // namespace ds
