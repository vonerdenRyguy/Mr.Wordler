import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:namer_app/dictionary/definition_service.dart';
import 'package:namer_app/dictionary/local_meanings.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _sampleResponseBody = '''
[
  {
    "word": "cat",
    "meanings": [
      {
        "partOfSpeech": "noun",
        "definitions": [
          {"definition": "A small domesticated carnivorous mammal."},
          {"definition": "A second, later definition that should be ignored."}
        ]
      }
    ]
  }
]
''';

Future<Map<String, String>> _none() async => {};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('returns only the first/primary definition', () async {
    final service = DefinitionService(
      localMeanings: _none,
      client: MockClient((request) async => http.Response(_sampleResponseBody, 200)),
    );

    final definition = await service.getDefinition('cat');
    expect(definition, 'A small domesticated carnivorous mammal.');
  });

  test('caches a successful lookup so a second call skips the network', () async {
    int callCount = 0;
    final service = DefinitionService(
      localMeanings: _none,
      client: MockClient((request) async {
        callCount++;
        return http.Response(_sampleResponseBody, 200);
      }),
    );

    final first = await service.getDefinition('cat');
    final second = await service.getDefinition('CAT'); // case-insensitive cache key
    expect(first, 'A small domesticated carnivorous mammal.');
    expect(second, first);
    expect(callCount, 1);
  });

  test('a 404 (no definition) is cached as "no definition" rather than re-queried', () async {
    int callCount = 0;
    final service = DefinitionService(
      localMeanings: _none,
      client: MockClient((request) async {
        callCount++;
        return http.Response('Not Found', 404);
      }),
    );

    expect(await service.getDefinition('zzznotaword'), isNull);
    expect(await service.getDefinition('zzznotaword'), isNull);
    expect(callCount, 1);
  });

  test('a network failure fails quietly and is not cached (so it retries later)', () async {
    int callCount = 0;
    final service = DefinitionService(
      localMeanings: _none,
      client: MockClient((request) async {
        callCount++;
        throw const SocketExceptionStub();
      }),
    );

    expect(await service.getDefinition('offline'), isNull);
    expect(await service.getDefinition('offline'), isNull);
    // Not cached -- both calls actually tried the network.
    expect(callCount, 2);
  });

  test('an unexpected/malformed response body fails quietly instead of throwing', () async {
    final service = DefinitionService(
      localMeanings: _none,
      client: MockClient((request) async => http.Response('not json at all', 200)),
    );

    expect(await service.getDefinition('weird'), isNull);
  });

  // spec-23: the app's own meanings come first and need no network.
  test('a shipped meaning wins and never touches the network', () async {
    int callCount = 0;
    final service = DefinitionService(
      localMeanings: () async => {'cat': 'A small furry pet.'},
      client: MockClient((request) async {
        callCount++;
        return http.Response(_sampleResponseBody, 200);
      }),
    );
    expect(await service.getDefinition('CAT'), 'A small furry pet.');
    expect(callCount, 0);
  });

  test('a shipped meaning wins over an old cached website meaning', () async {
    SharedPreferences.setMockInitialValues({'definitionCache_cat': 'A domesticated carnivorous mammal.'});
    final service = DefinitionService(
      localMeanings: () async => {'cat': 'A small furry pet.'},
      client: MockClient((request) async => http.Response('Not Found', 404)),
    );
    expect(await service.getDefinition('cat'), 'A small furry pet.');
  });

  test('a word with no shipped meaning still asks the website', () async {
    final service = DefinitionService(
      localMeanings: () async => {'dog': 'A pet that barks.'},
      client: MockClient((request) async => http.Response(_sampleResponseBody, 200)),
    );
    expect(await service.getDefinition('cat'), 'A small domesticated carnivorous mammal.');
  });

  test('the parsers read both file shapes with lowercase keys', () {
    expect(parseMeaningsJson('{"Cat": "A pet.", "x": ""}'), {'cat': 'A pet.'});
    expect(parseHandMeanings('[{"word": "MEADOW", "meaning": "A field."}]'), {'meadow': 'A field.'});
  });

  test('the real shipped meanings load, hand-written ones included', () async {
    final m = await loadLocalMeanings();
    expect(m['meadow'], 'A field of grass and wild flowers.');
    expect(m['acorn'], 'The nut of an oak tree.');
    for (final e in m.entries) {
      expect(e.key, e.key.toLowerCase());
      expect(e.value.trim(), isNotEmpty);
    }
  });
}

// A minimal stand-in exception so this test doesn't need to import
// dart:io just to throw something that looks like a connectivity failure.
class SocketExceptionStub implements Exception {
  const SocketExceptionStub();
}
