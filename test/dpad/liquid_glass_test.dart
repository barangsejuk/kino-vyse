// Liquid Glass (lib/core/liquid.dart, widgets/liquid.dart, widgets/liquid_notice.dart): the switch
// in Settings, what it changes and puts back, that it is a person's own, and its notices.
import 'dart:async';
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vyse_tv/core/liquid.dart';
import 'package:vyse_tv/core/look.dart';
import 'package:vyse_tv/data/app_settings.dart';
import 'package:vyse_tv/data/profiles/profiles.dart';
import 'package:vyse_tv/screens/home/home_page.dart';
import 'package:vyse_tv/screens/player/player_menus.dart';
import 'package:vyse_tv/screens/player/player_stage.dart';
import 'package:vyse_tv/screens/shell/shell.dart';
import 'package:vyse_tv/widgets/common.dart';
import 'package:vyse_tv/widgets/dialogs/p2p_consent.dart';
import 'package:vyse_tv/widgets/liquid.dart';

import 'bed/phase8_pages.dart';
import 'harness.dart';

void main() {
  setUpAll(() => Bed.boot(as: TargetPlatform.windows));
  tearDown(() => AppSettings.liquidGlass.set(false));
  final desktop = OnScreens([Screens.desktop]);

  final glass = find.byType(LiquidPane);
  BuildContext home(WidgetTester t) => t.element(find.byType(HomePage).first);

  test('off unless chosen, and a setting of the person, not of the device', () {
    expect(AppSettings.liquidGlass.fallback, isFalse);
    expect(AppSettings.keys, contains('look.liquid'));
    expect(Profiles.mine('look.liquid'), isTrue);
    expect(AppSettings.synced, contains(AppSettings.liquidGlass));
  });

  test('a control\'s box is the plain one while it is off', () {
    const r = BorderRadius.all(Radius.circular(9));
    expect(Look.box(color: Colors.red, borderRadius: r), const BoxDecoration(color: Colors.red, borderRadius: r));
    expect(Look.box(color: Colors.red).runtimeType, BoxDecoration);
    AppSettings.liquidGlass.set(true);
    final box = Look.box(color: Colors.red, borderRadius: r);
    expect(box, isA<LiquidDecoration>());
    expect(box.borderRadius, r, reason: 'the focus ring reads its corners');
    // (from a plain box to a glass one, as the look goes on under a control that is animating)
    expect(Decoration.lerp(const BoxDecoration(color: Colors.blue), box, .5), isA<LiquidDecoration>());
    expect(Decoration.lerp(box, null, 1), isA<BoxDecoration>());
  });

  testWidgets('the switch in Settings turns the app to glass and back at once, and is saved', (t) async {
    await openSettings(t, 'Appearance', part: 'Look');
    await Bed.settle(t, rounds: 3);
    expect(glass, findsNothing);
    await Bed.dpadMode(t);
    Future<void> press() async {
      final row = find.ancestor(of: find.text('Liquid Glass'), matching: find.byType(Row)).first;
      await Bed.focus(t, find.descendant(of: row, matching: find.byType(Pressable)).first);
      await Bed.ok(t);
      await Bed.settle(t, rounds: 3);
    }

    await press();
    expect(AppSettings.liquidGlass.value, isTrue, reason: 'OK on the row\'s switch');
    expect(find.descendant(of: find.byType(SideRail), matching: glass), findsOneWidget);
    expect(find.byType(LiquidSwitch), findsWidgets);
    expect((await SharedPreferences.getInstance()).getBool('look.liquid'), isTrue);
    // a remote still has its ring, on the same switch
    expect(FocusManager.instance.primaryFocus?.context, isNotNull);

    await press();
    expect(AppSettings.liquidGlass.value, isFalse);
    expect(glass, findsNothing, reason: 'nothing of it is left');
    expect(find.byType(LiquidSwitch), findsNothing);
  }, variant: desktop);

  testWidgets('each profile has its own', (t) async {
    await t.runAsync(() async {
      final dir = await Directory.systemTemp.createTemp('vyse_glass');
      Profiles.debugDir = dir;
      try {
        await Profiles.prepare();
        AppSettings.liquidGlass.set(true);
        final kid = await Profiles.add('Kid', color: 2, settingKeys: const {}, youName: 'Me');
        final me = Profiles.list.value.first.id;
        await Profiles.swapTo(kid!.id);
        AppSettings.reload();
        expect(AppSettings.liquidGlass.value, isFalse, reason: 'Kid never chose it');
        await Profiles.swapTo(me);
        AppSettings.reload();
        expect(AppSettings.liquidGlass.value, isTrue);
      } finally {
        Profiles.debugDir = null;
        await dir.delete(recursive: true);
      }
    });
  });

  testWidgets('arrows walk the glass rail, and the drop goes where you are', (t) async {
    AppSettings.liquidGlass.set(true);
    await Bed.pumpShell(t);
    await Bed.dpadMode(t);
    await Bed.openSection(t, 'discover');
    await Bed.settle(t, rounds: 3);
    final track = find.descendant(of: find.byType(SideRail), matching: find.byType(LiquidTrack));
    expect(t.widget<LiquidTrack>(track).selected, 'discover');
    expect(t.takeException(), isNull);
  }, variant: desktop);

  testWidgets('a dialog is glass, and Back closes it', (t) async {
    AppSettings.liquidGlass.set(true);
    await Bed.pumpShell(t);
    unawaited(allowP2p(home(t)));
    await Bed.settle(t, rounds: 4);
    expect(find.descendant(of: find.byType(VyseAlertDialog), matching: glass), findsOneWidget);
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await Bed.settle(t, rounds: 4);
    expect(find.byType(VyseAlertDialog), findsNothing);
  }, variant: desktop);

  testWidgets('a menu starts to go the moment it is closed, and is gone in under half a second', (t) async {
    AppSettings.liquidGlass.set(true);
    await Bed.pumpShell(t);
    String? picked;
    final at = home(t);
    unawaited(showVyseMenu<String>(
      context: at,
      position: const RelativeRect.fromLTRB(300, 200, 1040, 660),
      items: const [PopupMenuItem(value: 'a', child: Text('First thing')), PopupMenuItem(value: 'b', child: Text('Second thing'))],
    ).then((v) => picked = v));
    await Bed.settle(t, rounds: 4);
    double clear() => t.widgetList<Opacity>(find.ancestor(of: find.text('First thing'), matching: find.byType(Opacity))).fold(1.0, (o, w) => o * w.opacity);
    expect(clear(), 1);
    await t.tap(find.text('Second thing'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 60));
    expect(clear(), lessThan(.6));
    await t.pump(const Duration(milliseconds: 320));
    await t.pump();
    expect(find.text('First thing'), findsNothing);
    expect(picked, 'b');
  }, variant: desktop);

  testWidgets('the drop goes on from where it is, and goes when nothing is picked', (t) async {
    AppSettings.liquidGlass.set(true);
    var picked = 0 as int?;
    late StateSetter set;
    await t.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: StatefulBuilder(builder: (context, s) {
          set = s;
          return LiquidTrack(
            selected: picked,
            child: Row(mainAxisSize: MainAxisSize.min, children: [for (var i = 0; i < 4; i++) LiquidSpot(id: i, child: const SizedBox(width: 80, height: 40))]),
          );
        }),
      ),
    ));
    for (final next in [3, 1, null, 2]) {
      set(() => picked = next);
      await t.pump();
      await t.pump(const Duration(milliseconds: 120));
      expect(t.takeException(), isNull);
    }
    await t.pumpAndSettle();
    final paint = find.descendant(of: find.byType(LiquidTrack), matching: find.byType(CustomPaint));
    expect(paint, paints..rrect());
    set(() => picked = null);
    await t.pumpAndSettle();
    expect(paint, paintsNothing);
  }, variant: desktop);

  testWidgets('the player shows a few keys; More has the rest, opens them, and keeps the controls up', (t) async {
    AppSettings.liquidGlass.set(true);
    await Bed.openPlayer(t, series: true);
    await Bed.down(t);
    Finder key(String tip) => find.byWidgetPredicate((w) => w is Pressable && w.tooltip == tip);
    for (final tip in const ['Episodes (E)', 'Subtitles (C)', 'More', 'Full screen (F)']) {
      expect(key(tip), findsOneWidget, reason: tip);
    }
    for (final tip in const ['Audio', 'Quality', 'Sources', 'Speed', 'Settings (S)', 'Aspect ratio (A)', 'Change source']) {
      expect(key(tip), findsNothing, reason: '$tip is behind More');
    }
    // with the arrows: onto More, OK, down the list to Speed, OK
    final more = Bed.nodeOf(t, key('More'));
    for (var i = 0; i < 6 && !Bed.focused().contains('StageDock'); i++) {
      await Bed.down(t);
    }
    for (var i = 0; i < 8 && !more.hasPrimaryFocus; i++) {
      await Bed.right(t);
    }
    for (var i = 0; i < 8 && !more.hasPrimaryFocus; i++) {
      await Bed.left(t);
    }
    expect(more.hasPrimaryFocus, isTrue);
    await Bed.ok(t);
    await Bed.settle(t, rounds: 3);
    for (final name in const ['Audio', 'Quality', 'Sources', 'Speed', 'Aspect ratio', 'Settings']) {
      expect(find.text(name), findsOneWidget, reason: '$name is in the list');
    }
    await t.pump(const Duration(seconds: 6));
    expect(t.widget<ExcludeFocus>(find.ancestor(of: find.byType(StageDock), matching: find.byType(ExcludeFocus)).first).excluding, isFalse, reason: 'the controls wait for the list');
    await Bed.back(t);
    await Bed.settle(t, rounds: 3);
    expect(find.text('Quality'), findsNothing, reason: 'Back only closes the list');
    expect(more.hasPrimaryFocus, isTrue, reason: 'and is back on More');
    await Bed.ok(t);
    await Bed.settle(t, rounds: 3);
    await t.tap(find.text('Speed'));
    await Bed.settle(t, rounds: 4);
    expect(t.widget<PlayerPanel>(find.byType(PlayerPanel)).open, isTrue);
    expect(t.widget<PlayerPanel>(find.byType(PlayerPanel)).tab, MenuTab.speed);
    await Bed.back(t);
    await Bed.closePlayer(t);
  }, variant: OnScreens(const [Screens.laptop, Screen('window', Size(700, 480))]));

  group('notices', () {
    Future<void> start(WidgetTester t) async {
      AppSettings.liquidGlass.set(true);
      await Bed.pumpShell(t);
    }

    double seen(WidgetTester t, String text) => t
        .widgetList<Opacity>(find.ancestor(of: find.text(text), matching: find.byType(Opacity)))
        .fold(1.0, (o, w) => o * w.opacity);

    Future<void> gone(WidgetTester t) async {
      for (var i = 0; i < 14; i++) {
        await t.pump(const Duration(milliseconds: 700));
      }
    }

    testWidgets('it falls, opens, says its words, and is taken back up', (t) async {
      await start(t);
      showToast(home(t), const Text('Saved'));
      await t.pump();
      await t.pump();
      await t.pump(const Duration(milliseconds: 250));
      expect(seen(t, 'Saved'), 0, reason: 'a drop first: no room for words yet');
      await t.pump(const Duration(milliseconds: 900));
      expect(seen(t, 'Saved'), 1);
      expect(find.byType(SnackBar), findsNothing);
      await t.pump(const Duration(milliseconds: 1900));
      await t.pump(const Duration(milliseconds: 200));
      expect(find.text('Saved'), findsOneWidget, reason: 'it is on its way up');
      expect(seen(t, 'Saved'), lessThan(1), reason: 'its words go first');
      await t.pump(const Duration(milliseconds: 600));
      await t.pump();
      expect(find.text('Saved'), findsNothing);
    }, variant: desktop);

    testWidgets('a second lands over the first; both go by themselves', (t) async {
      await start(t);
      showToast(home(t), const Text('First'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 600));
      showToast(home(t), const Text('Second'));
      await t.pump();
      await t.pump();
      await t.pump(const Duration(milliseconds: 1200));
      final first = t.getRect(find.text('First')), second = t.getRect(find.text('Second'));
      expect(first.height, lessThan(second.height), reason: 'the older one steps back');
      await gone(t);
      expect(find.text('First'), findsNothing);
      expect(find.text('Second'), findsNothing);
    }, variant: desktop);

    testWidgets('a press does what it is for; a flick up puts it away', (t) async {
      await start(t);
      var opened = 0;
      showToast(home(t), const Text('A message'), onTap: () => opened++);
      await t.pump();
      await t.pump();
      await t.pump(const Duration(milliseconds: 1200));
      await t.tap(find.text('A message'));
      expect(opened, 1);
      await t.pump();
      await t.pump(const Duration(milliseconds: 900));
      await t.pump();
      expect(find.text('A message'), findsNothing);

      showToast(home(t), const Text('Another'), stay: const Duration(seconds: 30));
      await t.pump();
      await t.pump();
      await t.pump(const Duration(milliseconds: 1200));
      await t.fling(find.text('Another'), const Offset(0, -60), 900);
      await t.pump();
      await t.pump(const Duration(milliseconds: 900));
      await t.pump();
      expect(find.text('Another'), findsNothing);
    }, variant: desktop);

    testWidgets('a mouse resting on it keeps it', (t) async {
      await start(t);
      showToast(home(t), const Text('Wait'));
      await t.pump();
      await t.pump();
      await t.pump(const Duration(milliseconds: 1200));
      final mouse = await t.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(t.getCenter(find.text('Wait')));
      await t.pump(const Duration(seconds: 9));
      expect(find.text('Wait'), findsOneWidget);
      await mouse.moveTo(const Offset(20, 600));
      await t.pump();
      await gone(t);
      await mouse.removePointer();
      expect(find.text('Wait'), findsNothing);
    }, variant: desktop);

    testWidgets('with less motion asked for it is simply there', (t) async {
      t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await start(t);
      showToast(home(t), const Text('Still'));
      await t.pump();
      await t.pump();
      expect(seen(t, 'Still'), 1);
      await gone(t);
      expect(find.text('Still'), findsNothing);
    }, variant: desktop);
  });
}
