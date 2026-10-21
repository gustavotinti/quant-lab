/// Thrown when a JSON payload does not match the contract the app expects.
///
/// Repositories translate it into a feature-level failure; it never reaches
/// the widget tree.
class JsonContractException implements Exception {
  const JsonContractException(this.path, this.expected, this.actual);

  /// JSONPath-like location of the offending value, e.g. `$.macro.selic`.
  final String path;
  final String expected;
  final Object? actual;

  @override
  String toString() =>
      'JsonContractException: expected $expected at $path, '
      'got ${actual == null ? 'null' : actual.runtimeType}';
}

/// A read-only, typed view over a decoded JSON object.
///
/// Optional getters return `null` when a key is absent or null but throw
/// [JsonContractException] when the value has the wrong type, so schema
/// drift is detected at the repository boundary instead of inside `build`.
final class JsonObject {
  JsonObject(this._map, [this.path = r'$']);

  /// Wraps [value], which must be a JSON object.
  factory JsonObject.from(Object? value, [String path = r'$']) {
    if (value is Map<String, Object?>) return JsonObject(value, path);
    if (value is Map && value.keys.every((k) => k is String)) {
      return JsonObject(value.cast<String, Object?>(), path);
    }
    throw JsonContractException(path, 'object', value);
  }

  final Map<String, Object?> _map;
  final String path;

  String _at(String key) => '$path.$key';

  Object? operator [](String key) => _map[key];

  bool has(String key) => _map[key] != null;

  T? _optional<T>(String key, String expected) {
    final value = _map[key];
    if (value == null) return null;
    if (value case final T typed) return typed;
    throw JsonContractException(_at(key), expected, value);
  }

  String? string(String key) => _optional<String>(key, 'string');

  String requireString(String key) =>
      string(key) ?? (throw JsonContractException(_at(key), 'string', null));

  double? number(String key) => _optional<num>(key, 'number')?.toDouble();

  int? integer(String key) => _optional<num>(key, 'number')?.toInt();

  bool? boolean(String key) => _optional<bool>(key, 'boolean');

  JsonObject? object(String key) {
    final value = _map[key];
    return value == null ? null : JsonObject.from(value, _at(key));
  }

  /// A list value; an absent key yields an empty list.
  List<Object?> list(String key) =>
      _optional<List<Object?>>(key, 'array') ?? const [];

  /// A list whose elements must all be JSON objects.
  List<JsonObject> objects(String key) {
    final items = list(key);
    return [
      for (var i = 0; i < items.length; i++)
        JsonObject.from(items[i], '${_at(key)}[$i]'),
    ];
  }

  /// A list whose elements must all be strings.
  List<String> strings(String key) {
    final items = list(key);
    return [
      for (var i = 0; i < items.length; i++)
        if (items[i] case final String s)
          s
        else
          throw JsonContractException('${_at(key)}[$i]', 'string', items[i]),
    ];
  }

  /// Parses an ISO-8601 date/time string; unparsable strings yield null.
  DateTime? dateTime(String key) {
    final raw = string(key);
    return raw == null ? null : DateTime.tryParse(raw);
  }
}
