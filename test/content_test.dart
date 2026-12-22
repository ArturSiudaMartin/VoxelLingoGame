import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:voxel_lingo/art/voxel_characters.dart';
import 'package:voxel_lingo/art/voxel_icons.dart';
import 'package:voxel_lingo/art/voxel_props.dart';
import 'package:voxel_lingo/data/models/dialogue.dart';
import 'package:voxel_lingo/data/models/world.dart';
import 'package:voxel_lingo/services/judging/text_normalizer.dart';

/// Checks each course's authored content hangs together: every stop has a
/// person and a conversation, every conversation's links land somewhere,
/// every word an avatar says can be tapped for its English, and the badges
/// that gate the cities belong to the right course.
///
/// Run it after editing anything in assets/content. Each test lists every
/// problem it finds, with the file to open.
void main() {
  final badges =
      (_readJson('assets/content/common/badges.json')['badges'] as List)
          .cast<Map<String, dynamic>>();
  for (final code in ['es', 'sv']) {
    group(code, () => _checkCourse(code, badges));
  }

  test('badge ids are unique across courses', () {
    final seen = <Object?>{};
    _report([
      for (final badge in badges)
        if (!seen.add(badge['id']))
          'badges.json: the badge id "${badge['id']}" is used twice',
    ]);
  });
}

/// Fails with one line per problem.
void _report(List<String> problems) {
  if (problems.isEmpty) return;
  fail('${problems.length} to fix:\n  - ${problems.join('\n  - ')}');
}

Map<String, dynamic> _readJson(String path) {
  final file = File(path);
  if (!file.existsSync()) {
    throw StateError('$path is missing (is the name in manifest.json right?)');
  }
  final text = file.readAsStringSync();
  try {
    return (jsonDecode(text) as Map).cast<String, dynamic>();
  } on FormatException catch (e) {
    final line = '\n'.allMatches(text.substring(0, e.offset ?? 0)).length + 1;
    throw StateError(
      '$path is not valid JSON near line $line: ${e.message}. '
      'Usually a missing or extra comma, quote or bracket just before it.',
    );
  }
}

Conversation _readConversation(String path) {
  final json = _readJson(path);
  try {
    return Conversation.fromJson(json);
  } on TypeError catch (e) {
    throw StateError('$path has a missing or wrongly typed field: $e');
  }
}

void _checkCourse(String code, List<Map<String, dynamic>> badges) {
  final root = 'assets/content/$code';

  final world = WorldDef.fromJson(_readJson('$root/world.json'));
  final files = (_readJson('$root/manifest.json')['conversations'] as List)
      .cast<String>();
  final conversations = {
    for (final file in files)
      file: _readConversation('$root/conversations/$file'),
  };
  final byId = {for (final c in conversations.values) c.id: c};
  final glossary = (_readJson('$root/glossary.json')['words'] as Map)
      .cast<String, dynamic>();

  test('every conversation file is in the manifest', () {
    final onDisk = Directory('$root/conversations')
        .listSync()
        .map((f) => f.uri.pathSegments.last)
        .where((name) => name.endsWith('.json'))
        .toSet();
    _report([
      for (final name in onDisk.difference(files.toSet()))
        '$name is not listed in $code/manifest.json, so the app never loads it',
    ]);
  });

  test('conversation ids are unique', () {
    final seen = <String, String>{};
    final problems = <String>[];
    conversations.forEach((file, conversation) {
      final other = seen[conversation.id];
      if (other != null) {
        problems.add('$file and $other share the id "${conversation.id}"');
      }
      seen[conversation.id] = file;
    });
    _report(problems);
  });

  test('every stop has a person, a conversation and known art', () {
    final problems = <String>[];
    final stationIds = <String>{};
    for (final city in world.cities) {
      for (final station in city.stations) {
        final at = '$code/world.json, station "${station.id}"';
        if (!stationIds.add(station.id)) {
          problems.add('$at: this station id is used twice');
        }
        final npc = world.npc(station.npcId);
        if (npc == null) {
          problems.add('$at: no person "${station.npcId}" in "npcs"');
        } else {
          // Painted, or PNG art bundled under assets/art/.
          final art = File('assets/art/${npc.assetKey ?? npc.sprite}.png');
          if (!voxelCharacters.containsKey(npc.sprite) && !art.existsSync()) {
            problems.add('$at: "${npc.id}" has no art, expected ${art.path}');
          }
        }
        if (!byId.containsKey(station.conversationId)) {
          problems.add(
            '$at: no conversation has the id "${station.conversationId}"',
          );
        }
        final landmark = station.landmark;
        if (landmark != null && voxelProp(landmark.sprite) == null) {
          problems.add(
            '$at: unknown landmark "${landmark.sprite}" '
            '(names are in lib/art/voxel_props.dart)',
          );
        }
        if (station.prop != null && voxelProp(station.prop!) == null) {
          problems.add(
            '$at: unknown prop "${station.prop}" '
            '(names are in lib/art/voxel_props.dart)',
          );
        }
        final prerequisite = station.requiresStationId;
        if (prerequisite != null) {
          // Prerequisites come earlier on the same street, so walking
          // forward always meets them first.
          final index = city.stations.indexWhere((s) => s.id == prerequisite);
          if (index < 0 || index >= city.stations.indexOf(station)) {
            problems.add(
              '$at: requires "$prerequisite", which must come earlier in '
              'the same city',
            );
          }
        }
      }
    }
    _report(problems);
  });

  test('every link inside a conversation lands on a real node', () {
    final problems = <String>[];
    conversations.forEach((file, conversation) {
      final nodes = conversation.nodes;
      void link(String from, String field, String target) {
        if (!nodes.containsKey(target)) {
          problems.add(
            '$file, $from: "$field" points to "$target", '
            'which is not a node in this file',
          );
        }
      }

      link('top level', 'start', conversation.startNodeId);
      if (!nodes.values.any((n) => n.isEnd)) {
        problems.add('$file: no node has "end": true, so it never finishes');
      }
      for (final node in nodes.values) {
        final at = 'node "${node.id}"';
        if (!node.isEnd &&
            node.autoAdvanceTo == null &&
            node.expected.isEmpty) {
          problems.add(
            '$file, $at: needs "expected", "autoAdvanceTo" or '
            '"end": true, or the conversation gets stuck here',
          );
        }
        if (node.autoAdvanceTo case final next?) {
          link(at, 'autoAdvanceTo', next);
        }
        for (final response in node.expected) {
          link('$at, answer "${response.id}"', 'next', response.nextNodeId);
          for (final slip in response.slips) {
            link(
              '$at, slip "${slip.id}"',
              'correctedNodeId',
              slip.correctedNodeId,
            );
          }
        }
      }
      for (final fallback in conversation.fallbacks) {
        if (fallback.returnToNodeId case final back?) {
          link('fallback "${fallback.id}"', 'returnTo', back);
        }
      }
    });
    _report(problems);
  });

  List<AvatarLine> linesOf(Conversation conversation) => [
    for (final node in conversation.nodes.values) node.line,
    for (final fallback in conversation.fallbacks) fallback.line,
  ];

  test('speakers and icons exist', () {
    final problems = <String>[];
    conversations.forEach((file, conversation) {
      for (final line in linesOf(conversation)) {
        final at = '$file, line "${line.standard}"';
        if (world.npc(line.speakerId) == null) {
          problems.add(
            '$at: speaker "${line.speakerId}" is not in $code/world.json',
          );
        }
        for (final cue in line.cues) {
          if (cue.type == CueType.icon && voxelIcon(cue.icon ?? '') == null) {
            problems.add(
              '$at: unknown icon "${cue.icon}" '
              '(names are in lib/art/voxel_icons.dart)',
            );
          }
        }
      }
    });
    _report(problems);
  });

  test('the glossary covers every word an avatar says', () {
    final missing = <String, String>{};
    conversations.forEach((file, conversation) {
      for (final line in linesOf(conversation)) {
        for (final text in [line.simple, line.standard]) {
          for (final word in TextNormalizer.tokenize(
            text,
            dropFillers: false,
          )) {
            if (!glossary.containsKey(word)) {
              missing.putIfAbsent(word, () => file);
            }
          }
        }
      }
    });
    _report([
      for (final word in missing.keys.toList()..sort())
        'add "$word" to $code/glossary.json (said in ${missing[word]})',
    ]);
  });

  test("the world, intro and greeter are this course's own", () {
    _report([
      if (world.languageCode != code)
        '$code/world.json: "language" should be "$code"',
      if (!byId.containsKey(world.introConversationId))
        '$code/world.json: "introConversation" '
            '"${world.introConversationId}" does not exist',
      if (world.npc(world.greeterId) == null)
        '$code/world.json: the greeter "${world.greeterId}" is not in "npcs"',
      for (final MapEntry(key: file, value: c) in conversations.entries)
        if (c.languageCode != code) '$file: "language" should be "$code"',
    ]);
  });

  test('badges that gate this course belong to it and can be earned', () {
    final problems = <String>[];
    final stationIds = {
      for (final city in world.cities)
        for (final station in city.stations) station.id,
    }..add(world.introConversationId);
    final mine = badges.where((b) => b['language'] == code).toList();
    expect(mine, isNotEmpty, reason: 'badges.json has none for "$code"');
    final mineIds = mine.map((b) => b['id']).toSet();
    for (final badge in mine) {
      final at = 'badges.json, "${badge['id']}"';
      for (final id in (badge['awardedFor'] as List? ?? const [])) {
        if (!stationIds.contains(id)) {
          problems.add('$at: "awardedFor" names "$id", which is no station');
        }
      }
      for (final id in (badge['unlocksCities'] as List? ?? const [])) {
        if (world.city(id as String) == null) {
          problems.add('$at: "unlocksCities" names "$id", which is no city');
        }
      }
    }
    void needs(String where, String badgeId) {
      if (!mineIds.contains(badgeId)) {
        problems.add('$code/world.json, $where: no "$code" badge "$badgeId"');
      }
    }

    for (final city in world.cities) {
      if (city.requiresBadgeId case final id?) needs('city "${city.id}"', id);
      for (final station in city.stations) {
        if (station.requiresBadgeId case final id?) {
          needs('station "${station.id}"', id);
        }
      }
    }
    for (final path in world.paths) {
      needs('path "${path.id}"', path.badgeId);
    }
    _report(problems);
  });

  test('the placement check is well formed', () {
    final problems = <String>[];
    final exam = _readJson('$root/exam.json');
    if (exam['language'] != code) {
      problems.add('$code/exam.json: "language" should be "$code"');
    }
    final questions = (exam['questions'] as List).cast<Map<String, dynamic>>();
    if (questions.length < 8) {
      problems.add('$code/exam.json: needs at least 8 questions');
    }
    for (final q in questions) {
      final at = '$code/exam.json, question "${q['id']}"';
      if (q['type'] == 'spoken') {
        if ((q['accept'] as List? ?? const []).isEmpty) {
          problems.add('$at: "accept" needs at least one answer');
        }
      } else {
        final options = q['options'] as List? ?? const [];
        final correct = q['correctIndex'];
        if (correct is! int || correct < 0 || correct >= options.length) {
          problems.add(
            '$at: "correctIndex" must be 0 to '
            '${options.length - 1} (the first option is 0)',
          );
        }
        if (options.toSet().length != options.length) {
          problems.add('$at: two options are the same');
        }
      }
    }
    _report(problems);
  });
}
