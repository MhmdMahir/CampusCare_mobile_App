import 'package:campus_care_app/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('team startup defaults to the existing direct-table cache', () {
    final team = Uri.parse('https://gxuddxxqlkqkujnatpqi.supabase.co/');
    expect(useDirectSharedSchema(team, legacy: false), isTrue);
    expect(useDirectSharedSchema(team, legacy: true), isFalse);
    expect(
      useDirectSharedSchema(team, legacy: false, override: false),
      isFalse,
    );
    final staging = Uri.parse('https://staging.example.invalid');
    expect(useDirectSharedSchema(staging, legacy: false), isFalse);
    expect(
      useDirectSharedSchema(staging, legacy: false, override: true),
      isTrue,
    );
  });
}
