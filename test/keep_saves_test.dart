import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/online/bridges_online.dart';
import 'package:namer_app/village/village_save.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('a village the game cannot read is set aside, and the first copy stays', () async {
    SharedPreferences.setMockInitialValues({'infiniteEstateVillageSave': '{"broken'});
    final prefs = await SharedPreferences.getInstance();
    final saves = VillageSaveController(prefix: '');
    expect(await saves.load(), isNull);
    expect(prefs.getString('infiniteEstateVillageSave_unreadable'), '{"broken');
    await prefs.setString('infiniteEstateVillageSave', 'worse');
    expect(await saves.load(), isNull);
    expect(prefs.getString('infiniteEstateVillageSave_unreadable'), '{"broken');
  });

  test('a new game never gets the number of one tidied away', () {
    final monday = DateTime.utc(2026, 12, 21), later = DateTime.utc(2026, 12, 30);
    final first = nextGameNumber(const [], monday);
    // Ten a day for a week, then all of them tidied away.
    var last = first;
    for (var day = 0; day < 7; day++) {
      for (var i = 0; i < 9; i++) {
        last = nextGameNumber([last], monday.add(Duration(days: day)));
      }
    }
    expect(nextGameNumber(const [], later), greaterThan(last));
    expect(nextGameNumber(const [3], monday), first, reason: 'above any old, small number');
    expect(nextGameNumber(const [], DateTime.utc(2026, 11)), 1);
    expect('s${nextGameNumber(const [], DateTime.utc(2050))}', matches(r'^s[0-9]{1,5}$'), reason: 'the rules allow five digits');
  });
}
