// Loads the built shared library like the Flutter app does (dynamic loader)
// and checks that EVERY function declared with AC_API in the public header is
// exported, so ffigen bindings never hit a missing symbol.
#include <gtest/gtest.h>

#include <fstream>
#include <iostream>
#include <regex>
#include <set>
#include <sstream>
#include <string>

#include "autocut_engine.h"

#if defined(_WIN32)
#include <windows.h>
using LibHandle = HMODULE;
static LibHandle open_lib(const char* path) { return LoadLibraryA(path); }
static void* find_sym(LibHandle h, const char* name) {
  return reinterpret_cast<void*>(GetProcAddress(h, name));
}
static void close_lib(LibHandle h) { FreeLibrary(h); }
#else
#include <dlfcn.h>
using LibHandle = void*;
static LibHandle open_lib(const char* path) { return dlopen(path, RTLD_NOW | RTLD_LOCAL); }
static void* find_sym(LibHandle h, const char* name) { return dlsym(h, name); }
static void close_lib(LibHandle h) { dlclose(h); }
#endif

namespace {

std::set<std::string> declared_functions() {
  std::ifstream in(AC_ENGINE_HEADER_PATH);
  EXPECT_TRUE(in.good()) << "cannot open " << AC_ENGINE_HEADER_PATH;
  std::stringstream ss;
  ss << in.rdbuf();
  const std::string text = ss.str();
  // "AC_API <return type> ac_name(" — return type may contain '*' and spaces.
  const std::regex decl(R"(AC_API\s+[A-Za-z_][A-Za-z0-9_\s\*]*?\b(ac_[A-Za-z0-9_]+)\s*\()");
  std::set<std::string> names;
  for (auto it = std::sregex_iterator(text.begin(), text.end(), decl); it != std::sregex_iterator(); ++it) {
    names.insert((*it)[1].str());
  }
  return names;
}

}  // namespace

TEST(Exports, EveryDeclaredFunctionIsExported) {
  const std::set<std::string> names = declared_functions();
  ASSERT_GE(names.size(), 80u) << "header parsing found too few functions";
  LibHandle lib = open_lib(AC_ENGINE_LIBRARY_PATH);
  ASSERT_TRUE(lib != nullptr) << "cannot load " << AC_ENGINE_LIBRARY_PATH;
  std::set<std::string> missing;
  for (const auto& n : names) {
    if (find_sym(lib, n.c_str()) == nullptr) missing.insert(n);
  }
  close_lib(lib);
  std::string list;
  for (const auto& n : missing) list += n + " ";
  EXPECT_TRUE(missing.empty()) << missing.size() << " missing: " << list;
  std::cout << "[ checked  ] " << names.size() << " exported functions\n";
}

TEST(Exports, LinkedCallsWork) {
  EXPECT_EQ(ac_get_abi_version() >> 16, static_cast<uint32_t>(AC_ABI_VERSION_MAJOR));
  EXPECT_EQ(ac_get_abi_version() & 0xffffu, static_cast<uint32_t>(AC_ABI_VERSION_MINOR));
  EXPECT_NE(ac_get_version_string(), nullptr);
  EXPECT_EQ(ac_engine_create(nullptr, nullptr), AC_ERR_INVALID_ARGUMENT);
  EXPECT_STRNE(ac_last_error_message(), "");
}

// The public header must be pure ASCII: host compilers on non-UTF-8 code pages
// (MSVC C4819, e.g. cp932) would otherwise warn/fail without /utf-8.
TEST(AbiHeader, IsPureAscii) {
  std::ifstream in(AC_ENGINE_HEADER_PATH, std::ios::binary);
  ASSERT_TRUE(in.good());
  int line = 1;
  char c = 0;
  while (in.get(c)) {
    if (c == '\n') ++line;
    ASSERT_EQ(static_cast<unsigned char>(c) & 0x80, 0) << "non-ASCII byte at line " << line;
  }
}
