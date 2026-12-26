// Document <-> JSON (project file schema, overview §5.2 / engine-api §6.1).
// Unknown fields are preserved in `extra` and written back (round-trip).
#pragma once

#include <stdexcept>
#include <string>

#include "model/types.h"

namespace ac::model {

inline constexpr int kFormatVersion = 2;  // v2 (BE-TEXT): text clips carry "text"
inline constexpr int kMinReaderVersion = 1;

// Thrown by from_json on schema violations.
class SchemaError : public std::runtime_error {
 public:
  using std::runtime_error::runtime_error;
};

Json to_json(const Clip& c);
Json to_json(const Track& t);
Json to_json(const MediaRef& m);
// "partial" of a media item or of a probe result: {"ranges":[[startFl,endFl],...],
// "originalBytes":n}. null = the whole media. Throws SchemaError.
Json partial_to_json(const MediaRef& m);
void partial_from_json(const Json& j, MediaRef* m);
Json to_json(const Settings& s);
// Whole document in file format (without "ui", which the Project adds).
Json to_json(const Document& d);

Clip clip_from_json(const Json& j);
Track track_from_json(const Json& j);
MediaRef media_from_json(const Json& j);
Settings settings_from_json(const Json& j);
// Validates structure (main track first and gap-free, unique ids, known media).
Document document_from_json(const Json& j);

Json speed_to_json(const Speed& s);
Json transform_to_json(const Transform& t);
Json rational_to_json(core::Rational r);
core::Rational rational_from_json(const Json& j);

}  // namespace ac::model
