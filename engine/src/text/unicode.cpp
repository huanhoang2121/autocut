#include "text/unicode.h"

#include <algorithm>
#include <cstdint>

#include <hb.h>

namespace ac::text {

std::vector<uint32_t> utf8_decode(std::string_view s) {
  std::vector<uint32_t> out;
  out.reserve(s.size());
  size_t i = 0;
  while (i < s.size()) {
    const auto c = static_cast<unsigned char>(s[i]);
    uint32_t cp = 0xFFFD;
    size_t len = 1;
    if (c < 0x80) {
      cp = c;
    } else if ((c & 0xE0) == 0xC0) {
      len = 2;
      cp = c & 0x1Fu;
    } else if ((c & 0xF0) == 0xE0) {
      len = 3;
      cp = c & 0x0Fu;
    } else if ((c & 0xF8) == 0xF0) {
      len = 4;
      cp = c & 0x07u;
    } else {
      out.push_back(0xFFFD);
      ++i;
      continue;
    }
    if (i + len > s.size()) {
      out.push_back(0xFFFD);
      break;
    }
    bool ok = true;
    for (size_t k = 1; k < len; ++k) {
      const auto cc = static_cast<unsigned char>(s[i + k]);
      if ((cc & 0xC0) != 0x80) {
        ok = false;
        break;
      }
      cp = (cp << 6) | (cc & 0x3Fu);
    }
    if (!ok) {
      out.push_back(0xFFFD);
      ++i;
      continue;
    }
    const bool overlong = (len == 2 && cp < 0x80) || (len == 3 && cp < 0x800) || (len == 4 && cp < 0x10000);
    if (overlong || cp > 0x10FFFF || (cp >= 0xD800 && cp <= 0xDFFF)) cp = 0xFFFD;
    out.push_back(cp);
    i += len;
  }
  return out;
}

void utf8_append(std::string& out, uint32_t cp) {
  if (cp < 0x80) {
    out += static_cast<char>(cp);
  } else if (cp < 0x800) {
    out += static_cast<char>(0xC0 | (cp >> 6));
    out += static_cast<char>(0x80 | (cp & 0x3F));
  } else if (cp < 0x10000) {
    out += static_cast<char>(0xE0 | (cp >> 12));
    out += static_cast<char>(0x80 | ((cp >> 6) & 0x3F));
    out += static_cast<char>(0x80 | (cp & 0x3F));
  } else {
    out += static_cast<char>(0xF0 | (cp >> 18));
    out += static_cast<char>(0x80 | ((cp >> 12) & 0x3F));
    out += static_cast<char>(0x80 | ((cp >> 6) & 0x3F));
    out += static_cast<char>(0x80 | (cp & 0x3F));
  }
}

std::string utf8_encode(const std::vector<uint32_t>& cps) {
  std::string s;
  s.reserve(cps.size());
  for (uint32_t cp : cps) utf8_append(s, cp);
  return s;
}

namespace {

void decompose(hb_unicode_funcs_t* uf, uint32_t cp, std::vector<uint32_t>& out) {
  hb_codepoint_t a = 0, b = 0;
  if (hb_unicode_decompose(uf, cp, &a, &b)) {
    decompose(uf, a, out);
    if (b != 0) decompose(uf, b, out);
    return;
  }
  out.push_back(cp);
}

}  // namespace

std::string nfc(std::string_view s) {
  hb_unicode_funcs_t* uf = hb_unicode_funcs_get_default();
  const std::vector<uint32_t> in = utf8_decode(s);
  // 1. Canonical decomposition.
  std::vector<uint32_t> d;
  d.reserve(in.size() + 8);
  for (uint32_t cp : in) decompose(uf, cp, d);
  // 2. Canonical ordering of combining marks (stable sort of each run by ccc).
  auto ccc = [uf](uint32_t cp) { return static_cast<int>(hb_unicode_combining_class(uf, cp)); };
  for (size_t i = 0; i < d.size();) {
    if (ccc(d[i]) == 0) {
      ++i;
      continue;
    }
    size_t j = i;
    while (j < d.size() && ccc(d[j]) != 0) ++j;
    std::stable_sort(d.begin() + static_cast<std::ptrdiff_t>(i), d.begin() + static_cast<std::ptrdiff_t>(j),
                     [&](uint32_t x, uint32_t y) { return ccc(x) < ccc(y); });
    i = j;
  }
  // 3. Canonical composition: a character composes with the last starter
  // unless a character between them blocks it (ccc 0, or ccc >= its own).
  std::vector<uint32_t> out;
  out.reserve(d.size());
  size_t starter = SIZE_MAX;
  int last_ccc = 0;
  for (uint32_t cp : d) {
    const int c = ccc(cp);
    if (starter != SIZE_MAX) {
      const bool adjacent = out.size() == starter + 1;
      const bool blocked = !adjacent && (last_ccc == 0 || last_ccc >= c);
      hb_codepoint_t composed = 0;
      if (!blocked && hb_unicode_compose(uf, out[starter], cp, &composed)) {
        out[starter] = composed;
        continue;
      }
    }
    if (c == 0) starter = out.size();
    out.push_back(cp);
    last_ccc = c;
  }
  return utf8_encode(out);
}

std::vector<size_t> grapheme_starts(std::string_view s) {
  hb_unicode_funcs_t* uf = hb_unicode_funcs_get_default();
  constexpr uint32_t kZwj = 0x200D;
  const auto extends = [uf](uint32_t cp) {
    if (cp == 0x200C || cp == kZwj || (cp >= 0x1F3FB && cp <= 0x1F3FF) || (cp >= 0xE0020 && cp <= 0xE007F)) return true;
    if ((cp >= 0x1160 && cp <= 0x11FF) || (cp >= 0xD7B0 && cp <= 0xD7FB)) return true;  // Hangul vowels and finals
    const hb_unicode_general_category_t g = hb_unicode_general_category(uf, cp);
    return g == HB_UNICODE_GENERAL_CATEGORY_NON_SPACING_MARK || g == HB_UNICODE_GENERAL_CATEGORY_ENCLOSING_MARK ||
           g == HB_UNICODE_GENERAL_CATEGORY_SPACING_MARK;
  };
  const auto is_symbol = [](uint32_t cp) { return cp >= 0x1F000 || (cp >= 0x2190 && cp < 0x2C00); };
  std::vector<size_t> out;
  uint32_t before = 0;
  int flags = 0;  // regional indicators in a row
  for (size_t i = 0; i < s.size();) {
    size_t next = i + 1;
    while (next < s.size() && (static_cast<unsigned char>(s[next]) & 0xC0) == 0x80) ++next;
    const std::vector<uint32_t> cps = utf8_decode(s.substr(i, next - i));
    const uint32_t cp = cps.empty() ? 0xFFFD : cps.front();
    const bool flag = cp >= 0x1F1E6 && cp <= 0x1F1FF;
    const bool joins = extends(cp) || (before == kZwj && is_symbol(cp)) || (flag && flags % 2 == 1) ||
                       (before == '\r' && cp == '\n');
    if (out.empty() || !joins) out.push_back(i);
    flags = flag ? flags + 1 : 0;
    before = cp;
    i = next;
  }
  return out;
}

const std::vector<uint32_t>& vietnamese_letters() {
  // Built through nfc(): letters such as U+1EB7 (a + breve + dot below)
  // compose the dot below first, so pairwise composition is not enough.
  static const std::vector<uint32_t> letters = [] {
    std::vector<uint32_t> v;
    for (uint32_t c = 'a'; c <= 'z'; ++c) v.push_back(c);
    for (uint32_t c = 'A'; c <= 'Z'; ++c) v.push_back(c);
    v.push_back(0x0111);  // d with stroke
    v.push_back(0x0110);
    const struct {
      char base;
      uint32_t mod;  // 0, breve, circumflex, horn
    } vowels[] = {{'a', 0},      {'a', 0x0306}, {'a', 0x0302}, {'e', 0}, {'e', 0x0302}, {'i', 0},
                  {'o', 0},      {'o', 0x0302}, {'o', 0x031B}, {'u', 0}, {'u', 0x031B}, {'y', 0}};
    const uint32_t tones[] = {0, 0x0300, 0x0301, 0x0309, 0x0303, 0x0323};
    for (const bool upper : {false, true}) {
      for (const auto& vw : vowels) {
        for (uint32_t t : tones) {
          std::string s(1, upper ? static_cast<char>(vw.base - 'a' + 'A') : vw.base);
          if (vw.mod != 0) utf8_append(s, vw.mod);
          if (t != 0) utf8_append(s, t);
          const std::vector<uint32_t> cps = utf8_decode(nfc(s));
          if (cps.size() == 1) v.push_back(cps[0]);
        }
      }
    }
    std::sort(v.begin(), v.end());
    v.erase(std::unique(v.begin(), v.end()), v.end());
    return v;
  }();
  return letters;
}

}  // namespace ac::text
