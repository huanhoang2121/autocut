// Builders and a small checker for the JSON Schema subset the catalogue
// uses: type, enum, properties, required, additionalProperties:false, items,
// minimum/maximum, minItems/maxItems.

import 'protocol.dart';

Json str(String description, {List<String>? oneOf, bool nullable = false}) => {
  'type': nullable ? ['string', 'null'] : 'string',
  'description': description,
  'enum': ?oneOf,
};

Json number(String description, {num? min, num? max}) => {
  'type': 'number',
  'description': description,
  'minimum': ?min,
  'maximum': ?max,
};

Json integer(String description, {int? min, int? max}) => {
  'type': 'integer',
  'description': description,
  'minimum': ?min,
  'maximum': ?max,
};

Json boolean(String description) => {
  'type': 'boolean',
  'description': description,
};

Json listOf(Json items, String description, {int min = 0, int? max}) => {
  'type': 'array',
  'description': description,
  'items': items,
  if (min > 0) 'minItems': min,
  'maxItems': ?max,
};

Json object(
  Map<String, Json> properties, {
  List<String> required = const [],
  String? description,
  bool open = false,
  bool nullable = false,
}) => {
  'type': nullable ? ['object', 'null'] : 'object',
  'description': ?description,
  'properties': properties,
  if (required.isNotEmpty) 'required': required,
  if (!open) 'additionalProperties': false,
};

bool _isType(Object? v, String type) => switch (type) {
  'string' => v is String,
  'number' => v is num && v.isFinite,
  'integer' => v is int,
  'boolean' => v is bool,
  'array' => v is List,
  'object' => v is Map,
  'null' => v == null,
  _ => true,
};

/// Throws `bad_params` naming the first wrong parameter.
void checkSchema(Object? value, Json schema, [String path = '']) {
  Never bad(String why) => throw ControlException(
    ControlError.badParams,
    path.isEmpty ? why : '"$path" $why',
    details: {if (path.isNotEmpty) 'param': path},
  );

  final type = schema['type'];
  final types = type is List ? type.cast<String>() : [?(type as String?)];
  if (types.isNotEmpty && !types.any((t) => _isType(value, t))) {
    bad('must be ${types.join(' or ')}');
  }
  if (schema['enum'] case final List<Object?> options
      when value != null && !options.contains(value)) {
    bad('must be one of ${options.join(', ')}');
  }
  if (value is num) {
    if (schema['minimum'] case final num min when value < min) {
      bad('must be >= $min');
    }
    if (schema['maximum'] case final num max when value > max) {
      bad('must be <= $max');
    }
  }
  String join(Object? k) => path.isEmpty ? '$k' : '$path.$k';
  if (value is Map && schema['properties'] is Map) {
    final props = (schema['properties']! as Map).cast<String, Json>();
    for (final r in schema['required'] as List? ?? const []) {
      if (!value.containsKey(r)) {
        throw ControlException(
          ControlError.badParams,
          'missing "${join(r)}"',
          details: {'param': join(r)},
        );
      }
    }
    for (final e in value.entries) {
      final p = props[e.key];
      if (p != null) {
        checkSchema(e.value, p, join(e.key));
      } else if (schema['additionalProperties'] == false) {
        throw ControlException(
          ControlError.badParams,
          'unknown parameter "${join(e.key)}"',
          details: {'param': join(e.key), 'allowed': props.keys.toList()},
        );
      }
    }
  }
  if (value is List) {
    if (schema['minItems'] case final int n when value.length < n) {
      bad('needs at least $n item(s)');
    }
    if (schema['maxItems'] case final int n when value.length > n) {
      bad('allows at most $n items');
    }
    if (schema['items'] case final Json items) {
      for (final (i, v) in value.indexed) {
        checkSchema(v, items, '$path[$i]');
      }
    }
  }
}
