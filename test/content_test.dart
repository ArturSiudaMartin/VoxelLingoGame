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
void main() {
  final badges =
      ((jsonDecode(File('assets/content/common/badges.json').readAsStringSync())
                  as Map)['badges']
              as List)
          .cast<Map<String, dynamic>>();
  for (final code in ['es', 'sv']) {
    group(code, () => _checkCourse(code, badges));
  }

  test('badge ids are unique across courses', () {
    final ids = badges.map((b) => b['id']).toList();
    expect(ids.toSet().length, ids.length);
  });
}

void _checkCourse(String code, List<Map<String, dynamic>> badges) {
  final root = 'assets/content/$code';
  Map<String, dynamic> read(String path) =>
      (jsonDecode(File('$root/$path').readAsStringSync()) as Map)
          .cast<String, dynamic>();

  final world = WorldDef.fromJson(read('world.json'));
  final files = (read('manifest.json')['conversations'] as List).cast<String>();
  final conversations = {
    for (final file in files)
      file: Conversation.fromJson(read('conversations/$file')),
  };
  final byId = {for (final c in conversations.values) c.id: c};
  final glossary = (read('glossary.json')['words'] as Map)
      .cast<String, dynamic>();

  test('every conversation file is in the manifest', () {
    final onDisk = Directory('$root/conversations')
        .listSync()
        .map((f) => f.uri.pathSegments.last)
        .where((name) => name.endsWith('.json'))
        .toSet();
    expect(onDisk.difference(files.toSet()), isEmpty);
  });

  test('every stop has a person, a conversation and known art', () {
    final stationIds = <String>{};
    for (final city in world.cities) {
      for (final station in city.stations) {
        expect(
          stationIds.add(station.id),
          isTrue,
          reason: 'duplicate ${station.id}',
        );
        final npc = world.npc(station.npcId);
        expect(npc, isNotNull, reason: '${station.id} npc');
        // Painted, or generated art bundled under assets/art/.
        final art = File('assets/art/${npc!.assetKey ?? npc.sprite}.png');
        expect(
          voxelCharacters.containsKey(npc.sprite) || art.existsSync(),
          isTrue,
          reason: '${npc.id} sprite ${npc.sprite}',
        );
        expect(
          byId.containsKey(station.conversationId),
          isTrue,
          reason: '${station.id} conversation',
        );
        final landmark = station.landmark;
        if (landmark != null) {
          expect(
            voxelProp(landmark.sprite),
            isNotNull,
            reason: '${station.id} landmark',
          );
        }
        if (station.prop != null) {
          expect(
            voxelProp(station.prop!),
            isNotNull,
            reason: '${station.id} prop',
          );
        }
        final prerequisite = station.requiresStationId;
        if (prerequisite != null) {
          // Prerequisites come earlier on the same street, so walking
          // forward always meets them first.
          final index = city.stations.indexWhere((s) => s.id == prerequisite);
          expect(
            index,
            lessThan(city.stations.indexOf(station)),
            reason: '${station.id} requires $prerequisite',
          );
        }
      }
    }
  });

  test('every link inside a conversation lands on a real node', () {
    for (final conversation in conversations.values) {
      final nodes = conversation.nodes;
      final where = conversation.id;
      expect(
        nodes.containsKey(conversation.startNodeId),
        isTrue,
        reason: '$where start',
      );
      expect(
        nodes.values.any((n) => n.isEnd),
        isTrue,
        reason: '$where has no end',
      );
      for (final node in nodes.values) {
        final at = '$where/${node.id}';
        if (!node.isEnd) {
          expect(
            node.autoAdvanceTo != null || node.expected.isNotEmpty,
            isTrue,
            reason: '$at goes nowhere',
          );
        }
        if (node.autoAdvanceTo != null) {
          expect(
            nodes.containsKey(node.autoAdvanceTo),
            isTrue,
            reason: '$at auto',
          );
        }
        for (final response in node.expected) {
          expect(
            nodes.containsKey(response.nextNodeId),
            isTrue,
            reason: '$at/${response.id} next',
          );
          for (final slip in response.slips) {
            expect(
              nodes.containsKey(slip.correctedNodeId),
              isTrue,
              reason: '$at/${slip.id} correction',
            );
          }
        }
      }
      for (final fallback in conversation.fallbacks) {
        final back = fallback.returnToNodeId;
        if (back != null) {
          expect(
            nodes.containsKey(back),
            isTrue,
            reason: '$where/${fallback.id}',
          );
        }
      }
    }
  });

  test('speakers and icons exist', () {
    for (final conversation in conversations.values) {
      final lines = [
        for (final node in conversation.nodes.values) node.line,
        for (final fallback in conversation.fallbacks) fallback.line,
      ];
      for (final line in lines) {
        expect(
          world.npc(line.speakerId),
          isNotNull,
          reason: '${conversation.id} speaker ${line.speakerId}',
        );
        for (final cue in line.cues) {
          if (cue.type == CueType.icon) {
            expect(
              voxelIcon(cue.icon ?? ''),
              isNotNull,
              reason: '${conversation.id} icon ${cue.icon}',
            );
          }
        }
      }
    }
  });

  test('the glossary covers every word an avatar says', () {
    final missing = <String>{};
    for (final conversation in conversations.values) {
      final lines = [
        for (final node in conversation.nodes.values) node.line,
        for (final fallback in conversation.fallbacks) fallback.line,
      ];
      for (final line in lines) {
        for (final text in [line.simple, line.standard]) {
          for (final word in TextNormalizer.tokenize(
            text,
            dropFillers: false,
          )) {
            if (!glossary.containsKey(word)) missing.add(word);
          }
        }
      }
    }
    expect(missing.toList()..sort(), isEmpty);
  });

  test("the world, intro and greeter are this course's own", () {
    expect(world.languageCode, code);
    expect(byId.containsKey(world.introConversationId), isTrue);
    expect(world.npc(world.greeterId), isNotNull);
    for (final c in conversations.values) {
      expect(c.languageCode, code, reason: c.id);
    }
  });

  test('badges that gate this course belong to it and can be earned', () {
    final stationIds = {
      for (final city in world.cities)
        for (final station in city.stations) station.id,
    }..add(world.introConversationId);
    final mine = badges.where((b) => b['language'] == code).toList();
    expect(mine, isNotEmpty);
    final mineIds = mine.map((b) => b['id']).toSet();
    for (final badge in mine) {
      for (final id in (badge['awardedFor'] as List? ?? const [])) {
        expect(
          stationIds.contains(id),
          isTrue,
          reason: '${badge['id']} needs $id',
        );
      }
      for (final id in (badge['unlocksCities'] as List? ?? const [])) {
        expect(
          world.city(id as String),
          isNotNull,
          reason: '${badge['id']} opens $id',
        );
      }
    }
    for (final city in world.cities) {
      if (city.requiresBadgeId != null) {
        expect(mineIds.contains(city.requiresBadgeId), isTrue, reason: city.id);
      }
      for (final station in city.stations) {
        if (station.requiresBadgeId != null) {
          expect(
            mineIds.contains(station.requiresBadgeId),
            isTrue,
            reason: station.id,
          );
        }
      }
    }
    for (final path in world.paths) {
      expect(mineIds.contains(path.badgeId), isTrue, reason: path.id);
    }
  });

  test('the placement check is well formed', () {
    final exam = read('exam.json');
    expect(exam['language'], code);
    final questions = (exam['questions'] as List).cast<Map<String, dynamic>>();
    expect(questions.length, greaterThanOrEqualTo(8));
    for (final q in questions) {
      if (q['type'] == 'spoken') {
        expect((q['accept'] as List), isNotEmpty, reason: q['id'] as String);
      } else {
        final options = q['options'] as List;
        expect(
          q['correctIndex'],
          inInclusiveRange(0, options.length - 1),
          reason: q['id'] as String,
        );
        expect(
          options.toSet().length,
          options.length,
          reason: '${q['id']} duplicate options',
        );
      }
    }
  });
}
