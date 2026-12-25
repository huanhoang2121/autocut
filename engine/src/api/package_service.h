// Imports that wait for an answer about damaged media (ac_package_import_finish).
#pragma once

#include <map>
#include <memory>
#include <mutex>
#include <string>

namespace ac::package {
class StagedImport;
}

namespace ac::api {

class PackageService {
 public:
  PackageService();
  ~PackageService();  // removes what is still waiting

  void keep(std::unique_ptr<package::StagedImport> staged);
  // Null when there is none (or another call is finishing it).
  std::unique_ptr<package::StagedImport> take(const std::string& id);

 private:
  std::mutex m_;
  std::map<std::string, std::unique_ptr<package::StagedImport>> waiting_;
};

}  // namespace ac::api
