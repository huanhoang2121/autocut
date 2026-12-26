#include "media/fingerprint.h"

#include <algorithm>
#include <cstdio>
#include <memory>
#include <vector>

#include "media/partial_file.h"
#include "package/hash.h"
#include "persist/file_io.h"

namespace ac::media {

namespace {

void put_u64(std::vector<unsigned char>& out, uint64_t v) {
  for (int i = 0; i < 8; ++i) out.push_back(static_cast<unsigned char>(v >> (8 * i)));
}

struct FileCloser {
  void operator()(std::FILE* f) const noexcept { std::fclose(f); }
};

}  // namespace

FingerprintResult media_fingerprint(const std::filesystem::path& file, int64_t duration_fl) {
  FingerprintResult r;
  std::error_code ec;
  const uintmax_t size = std::filesystem::file_size(file, ec);
  if (ec) {
    r.code = AC_ERR_NOT_FOUND;
    r.message = "cannot stat file: " + ac::persist::to_u8(file);
    return r;
  }
  if (is_partial_file(file)) {
    bool partial = false;
    PartialInfo info;
    const auto st = read_partial_info(file, &partial, &info);
    r.code = st.code;
    r.message = st.message;
    r.value = info.fingerprint;
    return r;
  }
#if defined(_WIN32)
  std::unique_ptr<std::FILE, FileCloser> f(_wfopen(file.c_str(), L"rb"));
#else
  std::unique_ptr<std::FILE, FileCloser> f(std::fopen(file.c_str(), "rb"));
#endif
  if (!f) {
    r.code = AC_ERR_IO;
    r.message = "cannot open file: " + ac::persist::to_u8(file);
    return r;
  }

  // Layout hashed: u64 size | u64 duration | head | tail (tail overlaps head
  // for files < 2 MiB, which is harmless: the layout is still deterministic).
  std::vector<unsigned char> buf;
  const size_t head = static_cast<size_t>(std::min<uintmax_t>(size, kFingerprintChunk));
  buf.reserve(16 + 2 * head);
  put_u64(buf, static_cast<uint64_t>(size));
  put_u64(buf, static_cast<uint64_t>(duration_fl));
  const auto read_at = [&](uint64_t offset, size_t len) -> bool {
    const size_t at = buf.size();
    buf.resize(at + len);
#if defined(_WIN32)
    if (_fseeki64(f.get(), static_cast<long long>(offset), SEEK_SET) != 0) return false;
#else
    if (fseeko(f.get(), static_cast<off_t>(offset), SEEK_SET) != 0) return false;
#endif
    return std::fread(buf.data() + at, 1, len, f.get()) == len;
  };
  if (!read_at(0, head) || !read_at(size - head, head)) {
    r.code = AC_ERR_IO;
    r.message = "read failed: " + ac::persist::to_u8(file);
    return r;
  }
  r.value = "xxh3:" + ac::package::xxh3_128_hex(buf.data(), buf.size());
  return r;
}

}  // namespace ac::media
