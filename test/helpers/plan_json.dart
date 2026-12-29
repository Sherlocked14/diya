import 'dart:convert';
import 'dart:io';

/// The bundled plan file as a fresh map, safe for a test to change.
Map<String, dynamic> planJson() =>
    jsonDecode(File('assets/plan/plan.json').readAsStringSync())
        as Map<String, dynamic>;

/// The objects listed under [key], still attached to [json].
List<Map<String, dynamic>> objects(Map<String, dynamic> json, String key) =>
    (json[key] as List<dynamic>).cast<Map<String, dynamic>>();

/// The text of a plan file with this [revision], and with any other [change].
String planText(int revision, [void Function(Map<String, dynamic>)? change]) {
  final json = planJson()..['revision'] = revision;
  change?.call(json);
  return jsonEncode(json);
}
