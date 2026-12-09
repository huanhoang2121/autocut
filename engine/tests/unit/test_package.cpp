// .acpkg container (BE-11, ADR-010): hashes, ZIP64 STORE writer/reader,
// manifest, truncation/salvage, damaged entries, version gates, .part commit,
// and a short deterministic fuzz of the reader.
#include <gtest/gtest.h>

#include <chrono>
#include <cstdio>
#include <cstdlib>
#include <filesystem>
#include <fstream>
#include <random>
#include <string>
#include <vector>

#include "package/byte_io.h"
#include "package/hash.h"
#include "package/package_reader.h"
#include "package/package_writer.h"
#include "package/zip64.h"

namespace fs = std::filesystem;
using namespace ac::package;

namespace {

std::vector<uint8_t> pattern(size_t n, uint32_t seed) {
  std::vector<uint8_t> v(n);
  std::mt19937 rng(seed);
  for (auto& b : v) b = static_cast<uint8_t>(rng());
  return v;
}

EntryOptions media_opts(const std::string& id) {
  EntryOptions o;
  o.role = "media";
  o.align = true;
  o.zip64 = true;
  o.meta = Json{{"mediaId", id}};
  return o;
}

EntryOptions role(const char* r) {
  EntryOptions o;
  o.role = r;
  return o;
}

// A small but complete package in memory: project files + two media entries.
std::vector<uint8_t> build_package(size_t media_a = 100000, size_t media_b = 50000, size_t buffer = 4096,
                                   const Json& header_extra = Json::object()) {
  MemorySink sink;
  WriterOptions wo;
  wo.buffer_bytes = buffer;
  PackageWriter w(sink, wo);
  Json header = {{"kind", "full"}, {"project", {{"id", "p_1"}, {"name", u8"Talkshow 01-12"}}}};
  header.update(header_extra);
  EXPECT_TRUE(w.begin(header).ok());
  EXPECT_TRUE(w.add_bytes("project/project.acproj", R"({"format":"autocut.project"})", role("project")).ok());
  EXPECT_TRUE(w.add_bytes("project/summary.json", R"({"name":"x"})", role("project_summary")).ok());
  MemorySource a(pattern(media_a, 1));
  MemorySource b(pattern(media_b, 2));
  EXPECT_TRUE(w.add_from_source("media/m_01/source.mp4", a, media_opts("m_01")).ok());
  EXPECT_TRUE(w.add_from_source("media/m_02/source.m4a", b, media_opts("m_02")).ok());
  const auto st = w.finish(Json{{"kind", "full"}, {"partialMedia", false}, {"media", Json::array()}});
  EXPECT_TRUE(st.ok()) << st.message;
  return sink.data();
}

std::string slurp(const fs::path& p) {
  std::ifstream f(p, std::ios::binary);
  return std::string((std::istreambuf_iterator<char>(f)), std::istreambuf_iterator<char>());
}

}  // namespace

// ---------------------------------------------------------------------------
TEST(PackageHash, KnownVectorsAndStreamingEqualsOneShot) {
  const std::string s = "123456789";
  EXPECT_EQ(crc32_update(0, s.data(), s.size()), 0xCBF43926u);
  EXPECT_EQ(crc32_hex(0xCBF43926u), "cbf43926");
  EXPECT_EQ(xxh3_128_hex("", 0), "99aa06d3014798d86001c324468d497f");
  const auto data = pattern(1 << 20, 7);
  EntryHasher h;
  size_t at = 0;
  std::mt19937 rng(3);
  while (at < data.size()) {
    const size_t n = std::min<size_t>(data.size() - at, 1 + rng() % 70000);
    h.update(data.data() + at, n);
    at += n;
  }
  const Digest d = h.digest();
  EXPECT_EQ(d.xxh3, xxh3_128_hex(data.data(), data.size()));
  EXPECT_EQ(d.crc32, crc32_update(0, data.data(), data.size()));
  EXPECT_EQ(d.bytes, data.size());
}

TEST(PackageZip, EntryNameRules) {
  EXPECT_TRUE(zip::valid_entry_name("media/m_01/seg-000.mp4"));
  EXPECT_FALSE(zip::valid_entry_name(""));
  EXPECT_FALSE(zip::valid_entry_name("/abs"));
  EXPECT_FALSE(zip::valid_entry_name("a/../b"));
  EXPECT_FALSE(zip::valid_entry_name("a//b"));
  EXPECT_FALSE(zip::valid_entry_name("a\\b"));
  EXPECT_FALSE(zip::valid_entry_name(u8"media/tiếng việt.mp4"));
  EXPECT_FALSE(zip::valid_entry_name("C:x"));
  EXPECT_FALSE(zip::valid_entry_name(std::string(256, 'a')));
}

TEST(PackageZip, AlignmentPaddingAlwaysAligns) {
  for (uint64_t off = 0; off < 3 * 4096; off += 37) {
    for (bool z64 : {false, true}) {
      zip::LocalHeader h;
      h.name = "media/m_1/source.mkv";
      h.zip64 = z64;
      h.align_pad = zip::align_padding(off, h.name.size(), z64);
      EXPECT_EQ((off + zip::local_header_size(h)) % 4096, 0u) << off;
      EXPECT_LT(h.align_pad, 4096u + 2);
    }
  }
}

// ---------------------------------------------------------------------------
TEST(PackageRoundTrip, WriteThenOpenAndCopy) {
  const auto bytes = build_package();
  MemorySource src(bytes);
  ReaderLimits lim;
  lim.buffer_bytes = 4096;
  PackageReader r(src, lim);
  const auto st = r.open();
  ASSERT_TRUE(st.ok()) << st.message;
  EXPECT_FALSE(r.truncated());
  EXPECT_EQ(r.header()["format"], "autocut.package");
  EXPECT_EQ(r.header()["formatVersion"], 1);
  EXPECT_EQ(r.header()["project"]["name"], u8"Talkshow 01-12");
  EXPECT_EQ(r.manifest()["kind"], "full");
  ASSERT_EQ(r.entries().size(), 7u);  // magic, header, 2 project files, 2 media, manifest
  EXPECT_EQ(r.entries().front().name, "autocut-package");
  EXPECT_EQ(r.entries().back().name, "manifest.json");

  const EntryInfo* m1 = r.find("media/m_01/source.mp4");
  ASSERT_NE(m1, nullptr);
  EXPECT_EQ(m1->data_offset % 4096, 0u);  // ADR-010 rule 3
  EXPECT_EQ(m1->role, "media");
  EXPECT_EQ(m1->meta["mediaId"], "m_01");
  EXPECT_EQ(m1->size, 100000u);
  EXPECT_EQ(r.find("media/m_02/source.m4a")->data_offset % 4096, 0u);

  std::vector<uint8_t> out;
  ASSERT_TRUE(r.copy_entry("media/m_01/source.mp4", [&](const void* d, size_t n) {
                 out.insert(out.end(), static_cast<const uint8_t*>(d), static_cast<const uint8_t*>(d) + n);
                 return IoStatus{};
               }).ok());
  EXPECT_EQ(out, pattern(100000, 1));
  for (const auto& e : r.entries()) EXPECT_TRUE(r.verify_entry(e.name).ok()) << e.name;

  std::string proj;
  ASSERT_TRUE(r.read_small("project/project.acproj", 1 << 20, &proj).ok());
  EXPECT_EQ(proj, R"({"format":"autocut.project"})");
  // Every manifest record carries both integrity codes.
  for (const auto& rec : r.manifest()["entries"]) {
    EXPECT_EQ(rec["xxh3"].get<std::string>().size(), 32u);
    EXPECT_EQ(rec["crc32"].get<std::string>().size(), 8u);
  }
}

TEST(PackageRoundTrip, EmptyAndBufferSizedEntries) {
  MemorySink sink;
  WriterOptions wo;
  wo.buffer_bytes = 4096;
  PackageWriter w(sink, wo);
  ASSERT_TRUE(w.begin(Json::object()).ok());
  MemorySource empty(std::vector<uint8_t>{});
  MemorySource exact(pattern(4096 * 3, 9));
  ASSERT_TRUE(w.add_from_source("resources/empty.bin", empty, role("other")).ok());
  ASSERT_TRUE(w.add_from_source("media/m_1/source.bin", exact, media_opts("m_1")).ok());
  ASSERT_TRUE(w.finish(Json::object()).ok());
  MemorySource src(sink.data());
  PackageReader r(src);
  ASSERT_TRUE(r.open().ok());
  EXPECT_EQ(r.find("resources/empty.bin")->size, 0u);
  EXPECT_TRUE(r.verify_entry("resources/empty.bin").ok());
  EXPECT_TRUE(r.verify_entry("media/m_1/source.bin").ok());
}

TEST(PackageWriterApi, RejectsBadNamesDuplicatesAndMisuse) {
  MemorySink sink;
  PackageWriter w(sink);
  EXPECT_EQ(w.add_bytes("a.json", "{}", role("other")).code, AC_ERR_INVALID_STATE);  // before begin()
  ASSERT_TRUE(w.begin(Json::object()).ok());
  EXPECT_EQ(w.add_bytes("../evil", "x", role("other")).code, AC_ERR_INVALID_ARGUMENT);
  EXPECT_EQ(w.add_bytes("manifest.json", "x", role("other")).code, AC_ERR_INVALID_ARGUMENT);
  EXPECT_EQ(w.add_bytes("header.json", "x", role("other")).code, AC_ERR_INVALID_ARGUMENT);
  ASSERT_TRUE(w.add_bytes("a.json", "{}", role("other")).ok());
  EXPECT_EQ(w.add_bytes("a.json", "{}", role("other")).code, AC_ERR_INVALID_ARGUMENT);
  EXPECT_EQ(w.begin_entry("manifest.json", role("other")).code, AC_ERR_INVALID_ARGUMENT);
  ASSERT_TRUE(w.begin_entry("b.bin", role("other"), 10).ok());
  EXPECT_EQ(w.finish(Json::object()).code, AC_ERR_INVALID_STATE);  // entry still open
  ASSERT_TRUE(w.write("0123456789", 10).ok());
  ASSERT_TRUE(w.end_entry().ok());
  ASSERT_TRUE(w.finish(Json::object()).ok());
  EXPECT_EQ(w.add_bytes("c.json", "{}", role("other")).code, AC_ERR_INVALID_STATE);
}

TEST(PackageWriterApi, DiskFullAndFileTooLargeAreReported) {
  for (ac_result code : {AC_ERR_DISK_FULL, AC_ERR_FILE_TOO_LARGE}) {
    MemorySink sink;
    sink.set_capacity(20000, code);
    WriterOptions wo;
    wo.buffer_bytes = 4096;
    PackageWriter w(sink, wo);
    ASSERT_TRUE(w.begin(Json::object()).ok());
    MemorySource big(pattern(100000, 4));
    const auto st = w.add_from_source("media/m_1/source.mp4", big, media_opts("m_1"));
    EXPECT_EQ(st.code, code) << st.message;
    EXPECT_TRUE(w.failed());
    EXPECT_EQ(w.finish(Json::object()).code, AC_ERR_INVALID_STATE);
  }
}

TEST(PackageWriterApi, ProgressCanCancelWithinOneBuffer) {
  MemorySink sink;
  WriterOptions wo;
  wo.buffer_bytes = 4096;
  PackageWriter w(sink, wo);
  ASSERT_TRUE(w.begin(Json::object()).ok());
  MemorySource big(pattern(1 << 20, 5));
  int calls = 0;
  const auto st = w.add_from_source("media/m_1/source.mp4", big, media_opts("m_1"), [&](uint64_t) {
    return ++calls < 3;
  });
  EXPECT_EQ(st.code, AC_ERR_CANCELLED);
  EXPECT_EQ(calls, 3);
}

// ---------------------------------------------------------------------------
TEST(PackageReaderChecks, TruncatedCopyIsDetectedAndSalvaged) {
  const auto full = build_package();
  MemorySource probe(full);
  PackageReader pr(probe);
  ASSERT_TRUE(pr.open().ok());
  const uint64_t m2_end = pr.find("media/m_02/source.m4a")->data_offset;
  const uint64_t m1_data = pr.find("media/m_01/source.mp4")->data_offset;

  // Copy stopped in the middle of the second media file.
  std::vector<uint8_t> cut(full.begin(), full.begin() + static_cast<long>(m2_end + 1000));
  MemorySource src(cut);
  PackageReader r(src);
  const auto st = r.open();
  EXPECT_EQ(st.code, AC_ERR_CORRUPT_FILE);
  EXPECT_EQ(st.message.rfind("truncated:", 0), 0u) << st.message;
  EXPECT_TRUE(r.truncated());
  ASSERT_TRUE(r.salvage().ok());
  // Project part and first media survive; the cut media is not listed.
  ASSERT_NE(r.find("project/project.acproj"), nullptr);
  ASSERT_NE(r.find("media/m_01/source.mp4"), nullptr);
  EXPECT_EQ(r.find("media/m_01/source.mp4")->data_offset, m1_data);
  EXPECT_EQ(r.find("media/m_02/source.m4a"), nullptr);
  EXPECT_EQ(r.header()["project"]["name"], u8"Talkshow 01-12");
  EXPECT_TRUE(r.verify_entry("media/m_01/source.mp4").ok());  // CRC from the local header

  // Zero-filled tail (pre-allocated copy) is "truncated" too.
  std::vector<uint8_t> zeros = full;
  std::fill(zeros.begin() + static_cast<long>(m1_data), zeros.end(), 0);
  MemorySource zsrc(zeros);
  PackageReader zr(zsrc);
  EXPECT_TRUE(zr.open().message.rfind("truncated:", 0) == 0);
  ASSERT_TRUE(zr.salvage().ok());
  EXPECT_NE(zr.find("media/m_01/source.mp4"), nullptr);  // header intact; data is zeros
  EXPECT_EQ(zr.verify_entry("media/m_01/source.mp4").code, AC_ERR_CORRUPT_FILE);
}

TEST(PackageReaderChecks, DamagedMediaOnlyFailsThatEntry) {
  auto bytes = build_package();
  MemorySource probe(bytes);
  PackageReader pr(probe);
  ASSERT_TRUE(pr.open().ok());
  bytes[static_cast<size_t>(pr.find("media/m_02/source.m4a")->data_offset + 777)] ^= 0x40;
  MemorySource src(bytes);
  PackageReader r(src);
  ASSERT_TRUE(r.open().ok());  // structure is fine: the damage is inside media data
  EXPECT_TRUE(r.verify_entry("media/m_01/source.mp4").ok());
  const auto st = r.verify_entry("media/m_02/source.m4a");
  EXPECT_EQ(st.code, AC_ERR_CORRUPT_FILE);
  EXPECT_EQ(st.message, "entry_hash_mismatch: 'media/m_02/source.m4a'");
}

TEST(PackageReaderChecks, VersionGates) {
  {
    const auto bytes = build_package(1000, 1000, 4096, Json{{"minReaderVersion", 2}, {"writer", {{"app", "9.0"}}}});
    MemorySource src(bytes);
    PackageReader r(src);
    const auto st = r.open();
    EXPECT_EQ(st.code, AC_ERR_VERSION_TOO_NEW);
    EXPECT_NE(st.message.find("9.0"), std::string::npos) << st.message;
  }
  {  // a required entry with a role this reader does not know
    MemorySink sink;
    PackageWriter w(sink);
    ASSERT_TRUE(w.begin(Json::object()).ok());
    ASSERT_TRUE(w.add_bytes("future/data.bin", "x", role("hologram")).ok());
    EntryOptions optional = role("sparkles");
    optional.required = false;
    ASSERT_TRUE(w.add_bytes("future/extra.bin", "y", optional).ok());
    ASSERT_TRUE(w.finish(Json::object()).ok());
    MemorySource src(sink.data());
    PackageReader r(src);
    EXPECT_EQ(r.open().code, AC_ERR_VERSION_TOO_NEW);
  }
  {  // only optional unknown roles: fine
    MemorySink sink;
    PackageWriter w(sink);
    ASSERT_TRUE(w.begin(Json::object()).ok());
    EntryOptions optional = role("sparkles");
    optional.required = false;
    ASSERT_TRUE(w.add_bytes("future/extra.bin", "y", optional).ok());
    ASSERT_TRUE(w.finish(Json::object()).ok());
    MemorySource src(sink.data());
    PackageReader r(src);
    EXPECT_TRUE(r.open().ok());
  }
}

TEST(PackageReaderChecks, ForeignOrInconsistentFilesAreCorrupt) {
  MemorySource garbage(pattern(10000, 11));
  PackageReader g(garbage);
  EXPECT_EQ(g.open().code, AC_ERR_CORRUPT_FILE);
  EXPECT_EQ(g.salvage().code, AC_ERR_CORRUPT_FILE);

  // Manifest describing a different size than the archive.
  auto bytes = build_package();
  MemorySource probe(bytes);
  PackageReader pr(probe);
  ASSERT_TRUE(pr.open().ok());
  // Flip a byte inside manifest.json: its CRC (central directory) catches it.
  bytes[static_cast<size_t>(pr.find("manifest.json")->data_offset + 10)] ^= 0x01;
  MemorySource src(bytes);
  PackageReader r(src);
  const auto st = r.open();
  EXPECT_EQ(st.code, AC_ERR_CORRUPT_FILE);
  EXPECT_NE(st.message.find("manifest.json"), std::string::npos) << st.message;
}

TEST(PackageReaderChecks, CompressedEntryIsRefused) {
  auto bytes = build_package();
  MemorySource probe(bytes);
  PackageReader pr(probe);
  ASSERT_TRUE(pr.open().ok());
  // Set method=8 (deflate) in the central record of project.acproj.
  const std::string name = "project/project.acproj";
  for (size_t i = 0; i + 46 < bytes.size(); ++i) {
    if (zip::get32(&bytes[i]) == zip::kCentralSig && zip::get16(&bytes[i + 28]) == name.size() &&
        std::string(reinterpret_cast<char*>(&bytes[i + 46]), name.size()) == name) {
      bytes[i + 10] = 8;
      break;
    }
  }
  MemorySource src(bytes);
  PackageReader r(src);
  const auto st = r.open();
  EXPECT_EQ(st.code, AC_ERR_CORRUPT_FILE);
  EXPECT_NE(st.message.find("compressed"), std::string::npos) << st.message;
}

// ---------------------------------------------------------------------------
class PackageFileTest : public ::testing::Test {
 protected:
  void SetUp() override {
    std::random_device rd;
    root_ = fs::temp_directory_path() / fs::u8path(u8"autocut_pkg_" + std::to_string(rd()) + u8"_gói");
    fs::create_directories(root_);
  }
  void TearDown() override {
    std::error_code ec;
    fs::remove_all(root_, ec);
  }
  fs::path root_;
};

TEST_F(PackageFileTest, CommitRenamesPartAndNeverReplaces) {
  const fs::path media = root_ / fs::u8path(u8"video gốc.mp4");
  {
    std::ofstream f(media, std::ios::binary);
    const auto d = pattern(300000, 21);
    f.write(reinterpret_cast<const char*>(d.data()), static_cast<std::streamsize>(d.size()));
  }
  const fs::path target = unique_package_path(root_, u8"Talkshow: 01/12", [](const fs::path& p) { return fs::exists(p); });
  EXPECT_EQ(target.filename().u8string(), u8"Talkshow_ 01_12.acpkg");
  std::unique_ptr<PackageFile> pf;
  WriterOptions wo;
  wo.buffer_bytes = 64 * 1024;
  ASSERT_TRUE(PackageFile::create(target, wo, &pf).ok());
  EXPECT_TRUE(fs::exists(pf->part_path()));
  std::unique_ptr<FileSource> src;
  ASSERT_TRUE(FileSource::open(media, &src).ok());
  ASSERT_TRUE(pf->writer().begin(Json{{"kind", "full"}}).ok());
  ASSERT_TRUE(pf->writer().add_from_source("media/m_01/source.mp4", *src, media_opts("m_01")).ok());
  ASSERT_TRUE(pf->writer().finish(Json{{"kind", "full"}}).ok());
  EXPECT_FALSE(fs::exists(target));  // only the .part exists until commit
  const auto st = pf->commit(/*verify_full=*/true);
  ASSERT_TRUE(st.ok()) << st.message;
  EXPECT_TRUE(fs::exists(target));
  EXPECT_FALSE(fs::exists(pf->part_path()));

  // Read back from disk.
  std::unique_ptr<FileSource> in;
  ASSERT_TRUE(FileSource::open(target, &in).ok());
  PackageReader r(*in);
  ASSERT_TRUE(r.open().ok());
  EXPECT_TRUE(r.verify_entry("media/m_01/source.mp4").ok());

  // Same name again: the helper picks " (2)"; committing onto an existing name fails.
  EXPECT_EQ(unique_package_path(root_, u8"Talkshow: 01/12", [](const fs::path& p) { return fs::exists(p); })
                .filename()
                .u8string(),
            u8"Talkshow_ 01_12 (2).acpkg");
  std::unique_ptr<PackageFile> again;
  ASSERT_TRUE(PackageFile::create(target, wo, &again).ok());
  ASSERT_TRUE(again->writer().begin(Json::object()).ok());
  ASSERT_TRUE(again->writer().finish(Json::object()).ok());
  const auto st2 = again->commit(false);
  EXPECT_EQ(st2.code, AC_ERR_INVALID_ARGUMENT);
  EXPECT_EQ(st2.message.rfind("target_exists:", 0), 0u) << st2.message;
  EXPECT_FALSE(fs::exists(again->part_path()));
}

TEST_F(PackageFileTest, AbandonedWriterDeletesPart) {
  fs::path part;
  {
    std::unique_ptr<PackageFile> pf;
    ASSERT_TRUE(PackageFile::create(root_ / "x.acpkg", WriterOptions{}, &pf).ok());
    part = pf->part_path();
    ASSERT_TRUE(pf->writer().begin(Json::object()).ok());
    EXPECT_TRUE(fs::exists(part));
  }  // cancelled / error path: destructor cleans up
  EXPECT_FALSE(fs::exists(part));
  EXPECT_FALSE(fs::exists(root_ / "x.acpkg"));
}

TEST(PackageNames, SanitizeStem) {
  EXPECT_EQ(sanitize_file_stem("a<b>c:d\"e/f\\g|h?i*j"), "a_b_c_d_e_f_g_h_i_j");
  EXPECT_EQ(sanitize_file_stem("tail. "), "tail__");
  EXPECT_EQ(sanitize_file_stem("CON"), "_CON");
  EXPECT_EQ(sanitize_file_stem("nul.txt"), "_nul.txt");
  EXPECT_EQ(sanitize_file_stem(""), "_");
  const std::string viet = u8"ệ";  // 3 bytes
  std::string longname;
  for (int i = 0; i < 100; ++i) longname += viet;
  const std::string cut = sanitize_file_stem(longname);
  EXPECT_LE(cut.size(), 200u);
  EXPECT_EQ(cut.size() % 3, 0u);  // no split UTF-8 sequence
}

// ---------------------------------------------------------------------------
// Deterministic mini-fuzz: mutated packages must never crash, hang or throw;
// every outcome is a clean status. (libFuzzer target on CI: DevOps.)
TEST(PackageFuzz, MutatedPackagesNeverCrash) {
  const auto base = build_package(20000, 9000, 4096);
  std::mt19937 rng(20261209);
  int ok = 0, corrupt = 0, other = 0;
  const auto t0 = std::chrono::steady_clock::now();
  for (int iter = 0; iter < 3000; ++iter) {
    std::vector<uint8_t> b = base;
    const int kind = static_cast<int>(rng() % 5);
    const int edits = 1 + static_cast<int>(rng() % 8);
    for (int k = 0; k < edits && !b.empty(); ++k) {
      const size_t at = rng() % b.size();
      switch (kind) {
        case 0: b[at] ^= static_cast<uint8_t>(1u << (rng() % 8)); break;           // bit flip
        case 1: b[at] = static_cast<uint8_t>(rng()); break;                         // random byte
        case 2: b.resize(at); break;                                                // truncation
        case 3: b.insert(b.begin() + static_cast<long>(at), static_cast<uint8_t>(rng())); break;  // insertion
        default: {                                                                  // poke 0xFF.. into a field
          const size_t n = std::min<size_t>(8, b.size() - at);
          for (size_t i = 0; i < n; ++i) b[at + i] = 0xFF;
        }
      }
    }
    MemorySource src(std::move(b));
    ReaderLimits lim;
    lim.buffer_bytes = 4096;
    PackageReader r(src, lim);
    IoStatus st = r.open();
    if (!st.ok() && r.truncated()) st = r.salvage();
    if (st.ok()) {
      ++ok;
      for (const auto& e : r.entries()) (void)r.verify_entry(e.name);
    } else if (st.code == AC_ERR_CORRUPT_FILE) {
      ++corrupt;
    } else {
      ++other;
    }
  }
  const double ms = std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - t0).count();
  std::printf("[ fuzz ] 3000 mutated packages: %d opened, %d corrupt, %d other (%.0f ms)\n", ok, corrupt, other, ms);
  SUCCEED();
}

TEST(PackageFuzz, RandomBytesNeverCrash) {
  std::mt19937 rng(77);
  for (int iter = 0; iter < 2000; ++iter) {
    const size_t n = rng() % 2048;
    std::vector<uint8_t> b(n);
    for (auto& x : b) x = static_cast<uint8_t>(rng());
    if (n >= 4 && iter % 2 == 0) {  // make it look like a ZIP at least
      b[0] = 0x50; b[1] = 0x4b; b[2] = 0x03; b[3] = 0x04;
    }
    MemorySource src(std::move(b));
    PackageReader r(src);
    if (!r.open().ok() && r.truncated()) (void)r.salvage();
  }
  SUCCEED();
}

// Throughput of hashing + writing through the fixed buffer (memory sink).
TEST(PackagePerf, CopyThroughput) {
  const size_t n = size_t{256} << 20;
  std::vector<uint8_t> data(n, 0x5A);
  MemorySource src(std::move(data));
  MemorySink sink;
  sink.data().reserve(n + (1 << 20));
  PackageWriter w(sink);
  ASSERT_TRUE(w.begin(Json::object()).ok());
  const auto t0 = std::chrono::steady_clock::now();
  ASSERT_TRUE(w.add_from_source("media/m_1/source.bin", src, media_opts("m_1")).ok());
  const double s = std::chrono::duration<double>(std::chrono::steady_clock::now() - t0).count();
  ASSERT_TRUE(w.finish(Json::object()).ok());
  std::printf("[ perf ] package write 256 MiB (memory, XXH3-128 + CRC-32, 8 MiB buffer): %.0f MB/s\n",
              n / s / 1e6);
  EntryHasher h;
  const auto t1 = std::chrono::steady_clock::now();
  h.update(sink.data().data(), n);
  const double hs = std::chrono::duration<double>(std::chrono::steady_clock::now() - t1).count();
  std::printf("[ perf ] hashing only: %.0f MB/s\n", n / hs / 1e6);
}

// Writes a sample package to $AC_PACKAGE_DUMP (if set) so external ZIP tools
// (Python zipfile, 7-Zip) can be checked against it. Skipped otherwise.
TEST(PackageInterop, DumpForExternalTools) {
  const char* path = std::getenv("AC_PACKAGE_DUMP");
  if (path == nullptr || path[0] == '\0') GTEST_SKIP() << "set AC_PACKAGE_DUMP=<file> to write a sample";
  const auto bytes = build_package(300000, 70000, 64 * 1024);
  std::ofstream f(fs::u8path(path), std::ios::binary | std::ios::trunc);
  f.write(reinterpret_cast<const char*>(bytes.data()), static_cast<std::streamsize>(bytes.size()));
  SUCCEED();
}
