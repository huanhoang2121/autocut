// UTF-8 and Unicode normalisation helpers for the text layer (BE-TEXT).
// NFC uses HarfBuzz's built-in UCD tables (canonical decomposition, combining
// classes, canonical composition), so the engine needs no ICU.
#pragma once

#include <cstdint>
#include <string>
#include <string_view>
#include <vector>

namespace ac::text {

// Invalid sequences decode to U+FFFD.
std::vector<uint32_t> utf8_decode(std::string_view s);
std::string utf8_encode(const std::vector<uint32_t>& cps);
void utf8_append(std::string& out, uint32_t cp);

// Unicode Normalization Form C.
std::string nfc(std::string_view s);

// Byte offset of every character as the reader sees it (grapheme cluster):
// a letter with its marks, an emoji with its modifiers, a flag, ...
std::vector<size_t> grapheme_starts(std::string_view s);

// Every letter Vietnamese text needs: a-z, A-Z, đ/Đ and all precomposed
// vowels (a ă â e ê i o ô ơ u ư y, both cases) with the 5 tone marks.
const std::vector<uint32_t>& vietnamese_letters();

}  // namespace ac::text
