import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:voxel_lingo/art/voxel_characters.dart';
import 'package:voxel_lingo/art/voxel_icons.dart';
import 'package:voxel_lingo/art/voxel_props.dart';
import 'package:voxel_lingo/data/models/dialogue.dart';
import 'package:voxel_lingo/data/models/world.dart';
import 'package:voxel_lingo/services/judging/text_normalizer.dart';

/// Checks the authored Spanish content hangs together: every stop has a
/// person and a conversation, every conversation's links land somewhere, and
/// every word an avatar says can be tapped for its English.
void main() {
  const root = 'assets/content/es';
  Map<String, dynamic> read(String path) =>
      (jsonDecode(File('$root/$path').readAsStringSync()) as Map).cast<String, dynamic>();

  final world = WorldDef.fromJson(read('world.json'));
  final files = (read('manifest.json')['conversations'] as List).cast<String>();
  final conversations = {
    for (final file in files)
      file: Conversation.fromJson(read('conversations/$file')),
  };
  final byId = {for (final c in conversations.values) c.id: c};
  final glossary = (read('glossary.json')['words'] as Map).cast<String, dynamic>();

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
        expect(stationIds.add(station.id), isTrue, reason: 'duplicate ${station.id}');
        final npc = world.npc(station.npcId);
        expect(npc, isNotNull, reason: '${station.id} npc');
        // Painted, or generated art bundled under assets/art/.
        final art = File('assets/art/${npc!.assetKey ?? npc.sprite}.png');
        expect(voxelCharacters.containsKey(npc.sprite) || art.existsSync(), isTrue,
            reason: '${npc.id} sprite ${npc.sprite}');
        expect(byId.containsKey(station.conversationId), isTrue,
            reason: '${station.id} conversation');
        final landmark = station.landmark;
        if (landmark != null) {
          expect(voxelProp(landmark.sprite), isNotNull, reason: '${station.id} landmark');
        }
        if (station.prop != null) {
          expect(voxelProp(station.prop!), isNotNull, reason: '${station.id} prop');
        }
        final prerequisite = station.requiresStationId;
        if (prerequisite != null) {
          // Prerequisites come earlier on the same street, so walking
          // forward always meets them first.
          final index = city.stations.indexWhere((s) => s.id == prerequisite);
          expect(index, lessThan(city.stations.indexOf(station)),
              reason: '${station.id} requires $prerequisite');
        }
      }
    }
  });

  test('every link inside a conversation lands on a real node', () {
    for (final conversation in conversations.values) {
      final nodes = conversation.nodes;
      final where = conversation.id;
      expect(nodes.containsKey(conversation.startNodeId), isTrue, reason: '$where start');
      expect(nodes.values.any((n) => n.isEnd), isTrue, reason: '$where has no end');
      for (final node in nodes.values) {
        final at = '$where/${node.id}';
        if (!node.isEnd) {
          expect(node.autoAdvanceTo != null || node.expected.isNotEmpty, isTrue,
              reason: '$at goes nowhere');
        }
        if (node.autoAdvanceTo != null) {
          expect(nodes.containsKey(node.autoAdvanceTo), isTrue, reason: '$at auto');
        }
        for (final response in node.expected) {
          expect(nodes.containsKey(response.nextNodeId), isTrue,
              reason: '$at/${response.id} next');
          for (final slip in response.slips) {
            expect(nodes.containsKey(slip.correctedNodeId), isTrue,
                reason: '$at/${slip.id} correction');
          }
        }
      }
      for (final fallback in conversation.fallbacks) {
        final back = fallback.returnToNodeId;
        if (back != null) expect(nodes.containsKey(back), isTrue, reason: '$where/${fallback.id}');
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
        expect(world.npc(line.speakerId), isNotNull,
            reason: '${conversation.id} speaker ${line.speakerId}');
        for (final cue in line.cues) {
          if (cue.type == CueType.icon) {
            expect(voxelIcon(cue.icon ?? ''), isNotNull,
                reason: '${conversation.id} icon ${cue.icon}');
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
          for (final word in TextNormalizer.tokenize(text, dropFillers: false)) {
            if (!glossary.containsKey(word)) missing.add(word);
          }
        }
      }
    }
    expect(missing.toList()..sort(), isEmpty);
  });
}
