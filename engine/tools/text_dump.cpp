// ac_text_dump: renders a text preset over a black 9:16 canvas into a 32-bit
// BMP (BE-TEXT; visual review and font comparison).
//
//   ac_text_dump --out title.bmp
//   ac_text_dump --out t.bmp --font C:/path/Font.ttf --weight 800
//   ac_text_dump --out t.bmp --family "Be Vietnam Pro" --weight 800 --size 72
//   ac_text_dump --out s.bmp --preset hl_sub_karaoke_v1 --words "chao/ca/nha" --active 1
//
// Options: --out PATH (required), --preset NAME (hl_yellow_v1),
// --text TEXT (" / " = line break; default: the §13.3 test title),
// --words W1/W2/.. (karaoke words), --active N (karaoke word, -1 none),
// --font FILE (font file instead of the preset font), --family NAME (bundled
// or installed family instead of the preset font), --weight N,
// --size PX (text size at the 1080 reference width instead of the preset's),
// --resources DIR (bundled fonts; default: engine/assets),
// --width W --height H (canvas, default 1080x1920), --no-frame.
#include <cstdio>
#include <cstring>
#include <filesystem>
#include <fstream>
#include <string>
#include <vector>

#if defined(_WIN32)
#include <windows.h>
#include <shellapi.h>
#endif

#include "text/text_layer.h"
#include "text/unicode.h"

namespace {

std::vector<std::string> utf8_args(int argc, char** argv) {
  std::vector<std::string> a;
#if defined(_WIN32)
  (void)argc;
  (void)argv;
  int n = 0;
  LPWSTR* w = CommandLineToArgvW(GetCommandLineW(), &n);
  for (int i = 0; i < n; ++i) {
    const int len = WideCharToMultiByte(CP_UTF8, 0, w[i], -1, nullptr, 0, nullptr, nullptr);
    std::string s(static_cast<size_t>(len > 0 ? len - 1 : 0), '\0');
    if (len > 1) WideCharToMultiByte(CP_UTF8, 0, w[i], -1, s.data(), len, nullptr, nullptr);
    a.push_back(s);
  }
  LocalFree(w);
#else
  for (int i = 0; i < argc; ++i) a.emplace_back(argv[i]);
#endif
  return a;
}

std::string replace_all(std::string s, const std::string& from, const std::string& to) {
  for (size_t p = s.find(from); p != std::string::npos; p = s.find(from, p + to.size())) s.replace(p, from.size(), to);
  return s;
}

bool write_bmp(const std::string& path, int w, int h, const std::vector<uint8_t>& rgba) {
  std::ofstream f(std::filesystem::u8path(path), std::ios::binary);
  if (!f) return false;
  auto u32 = [&](uint32_t v) { f.write(reinterpret_cast<const char*>(&v), 4); };
  auto u16 = [&](uint16_t v) { f.write(reinterpret_cast<const char*>(&v), 2); };
  const uint32_t data = static_cast<uint32_t>(w) * static_cast<uint32_t>(h) * 4;
  f.write("BM", 2);
  u32(54 + data);
  u32(0);
  u32(54);
  u32(40);
  u32(static_cast<uint32_t>(w));
  u32(static_cast<uint32_t>(-h));  // top-down
  u16(1);
  u16(32);
  u32(0);
  u32(data);
  u32(2835);
  u32(2835);
  u32(0);
  u32(0);
  std::vector<uint8_t> bgra(rgba.size());
  for (size_t i = 0; i < rgba.size(); i += 4) {
    bgra[i] = rgba[i + 2];
    bgra[i + 1] = rgba[i + 1];
    bgra[i + 2] = rgba[i];
    bgra[i + 3] = 255;
  }
  f.write(reinterpret_cast<const char*>(bgra.data()), static_cast<std::streamsize>(bgra.size()));
  return static_cast<bool>(f);
}

}  // namespace

int main(int argc, char** argv) {
  using namespace ac::text;
  const auto args = utf8_args(argc, argv);
  std::string out, preset = kPresetTitle, font_file, resources = AC_ASSETS_DIR, words;
  std::string text = "Anh ch\xC3\xBA" "c m\xE1\xBB\xAB" "ng sinh nh\xE1\xBA\xAD" "t em / \xC4\x91\xC6\xB0\xE1\xBB\xA3" "c kh\xC3\xB4ng \xE1\xBA\xA1?";
  std::string family;
  int weight = -1, active = -1, width = 1080, height = 1920;
  float size = -1;
  bool frame = true;
  for (size_t i = 1; i < args.size(); ++i) {
    const std::string& a = args[i];
    auto next = [&]() { return i + 1 < args.size() ? args[++i] : std::string(); };
    if (a == "--out") out = next();
    else if (a == "--preset") preset = next();
    else if (a == "--text") text = next();
    else if (a == "--words") words = next();
    else if (a == "--active") active = std::stoi(next());
    else if (a == "--font") font_file = next();
    else if (a == "--weight") weight = std::stoi(next());
    else if (a == "--family") family = next();
    else if (a == "--size") size = std::stof(next());
    else if (a == "--resources") resources = next();
    else if (a == "--width") width = std::stoi(next());
    else if (a == "--height") height = std::stoi(next());
    else if (a == "--no-frame") frame = false;
    else {
      std::fprintf(stderr, "unknown option %s\n", a.c_str());
      return 2;
    }
  }
  if (out.empty()) {
    std::fprintf(stderr, "usage: ac_text_dump --out file.bmp [options] (see source header)\n");
    return 2;
  }
  const TextStyle* base = find_style(preset);
  if (base == nullptr) {
    std::fprintf(stderr, "unknown preset %s\n", preset.c_str());
    return 2;
  }
  TextStyle style = *base;  // local overrides for trying sizes
  if (size > 0) style.size_px = size;
  const TextStyle* st = &style;
  Json tj{{"preset", preset}};
  if (!words.empty()) {
    Json w = Json::array();
    int64_t t = 0;
    size_t a = 0;
    while (a <= words.size()) {
      const size_t b = words.find('/', a);
      w.push_back(Json{{"text", words.substr(a, b == std::string::npos ? std::string::npos : b - a)},
                       {"startFl", t}, {"endFl", t + 705600000 / 2}});
      t += 705600000 / 2;
      if (b == std::string::npos) break;
      a = b + 1;
    }
    tj["words"] = w;
  } else {
    tj["content"] = replace_all(text, " / ", "\n");
  }
  TextSpec spec;
  try {
    spec = TextSpec::from_json(tj);
  } catch (const std::exception& e) {
    std::fprintf(stderr, "bad text: %s\n", e.what());
    return 2;
  }
  FontPtr font;
  std::string msg;
  if (!font_file.empty()) {
    const auto faces = read_font_file(font_file, "system");
    if (faces.empty()) {
      std::fprintf(stderr, "not a font file: %s\n", font_file.c_str());
      return 1;
    }
    font = FontInstance::create(faces[0], weight > 0 ? weight : st->font.weight, &msg, st->font.opsz);
  } else {
    FontLibrary lib(resources);
    FontRef ref = st->font;
    if (!family.empty() && family != ref.family) {
      ref.family = family;
      ref.opsz = 0;
    }
    if (weight > 0) ref.weight = weight;
    font = lib.resolve(ref, font_chain(*st)).font;
  }
  if (!font) {
    std::fprintf(stderr, "no font: %s\n", msg.c_str());
    return 1;
  }
  const TextLayout layout = layout_text(spec, *st, *font);
  const Anchor an = default_anchor(static_cast<float>(width), static_cast<float>(height));
  const TextBitmap bmp = render_text(layout, spec, *st, *font, an, active);

  std::vector<uint8_t> canvas(static_cast<size_t>(width) * height * 4, 0);
  for (size_t i = 3; i < canvas.size(); i += 4) canvas[i] = 255;
  if (frame) {  // stand-in for the 16:9 source picture
    for (int y = static_cast<int>(an.frame_top); y < static_cast<int>(an.frame_bottom) && y < height; ++y)
      for (int x = 0; x < width; ++x) {
        uint8_t* p = &canvas[(static_cast<size_t>(y) * width + x) * 4];
        p[0] = p[1] = p[2] = 48;
      }
  }
  for (int y = 0; y < bmp.h; ++y) {
    for (int x = 0; x < bmp.w; ++x) {
      const int cx = bmp.x + x, cy = bmp.y + y;
      if (cx < 0 || cy < 0 || cx >= width || cy >= height) continue;
      const uint8_t* s = &bmp.rgba[(static_cast<size_t>(y) * bmp.w + x) * 4];
      uint8_t* d = &canvas[(static_cast<size_t>(cy) * width + cx) * 4];
      const int a = s[3];
      for (int c = 0; c < 3; ++c) d[c] = static_cast<uint8_t>((s[c] * a + d[c] * (255 - a) + 127) / 255);
    }
  }
  if (!write_bmp(out, width, height, canvas)) {
    std::fprintf(stderr, "cannot write %s\n", out.c_str());
    return 1;
  }
  Json info = layout.to_json();
  info["font"] = Json{{"family", font->face().family}, {"fileDefaultStyle", font->face().style}, {"path", font->face().path},
                      {"weight", font->weight()}};
  info["bitmap"] = Json{{"x", bmp.x}, {"y", bmp.y}, {"w", bmp.w}, {"h", bmp.h}};
  std::printf("%s\n", info.dump(2).c_str());
  return 0;
}
