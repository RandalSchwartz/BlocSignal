import 'dart:convert';

import 'package:a2ui_core/a2ui_core.dart';
import 'package:bloc_signals_genui/bloc_signals_genui.dart' show A2uiMessage;
import 'package:meta/meta.dart';

/// Internal message parsing, normalization, and ingestion budget helper for
/// `A2uiSurfaceBloc`.
@internal
class A2uiMessageParser {
  /// Creates an [A2uiMessageParser].
  const A2uiMessageParser({
    required this.maxChunkLength,
    required this.maxMessagesPerBatch,
    required this.maxComponentsPerSurface,
  });

  /// Maximum character length permitted for a single raw string chunk.
  final int maxChunkLength;

  /// Maximum number of messages permitted in a single batch or JSON array.
  final int maxMessagesPerBatch;

  /// Maximum number of components permitted on a single surface.
  final int maxComponentsPerSurface;

  /// Converts [map] to a `Map<String, dynamic>`, throwing [FormatException] if
  /// any key is not a [String].
  static Map<String, dynamic> toStringKeyedMap(
    Map<dynamic, dynamic> map, {
    String context = 'JSON object',
  }) {
    if (map is Map<String, dynamic>) {
      return map;
    }
    final result = <String, dynamic>{};
    for (final entry in map.entries) {
      final key = entry.key;
      if (key is! String) {
        throw FormatException(
          'Expected String keys in $context, got ${key.runtimeType}.',
        );
      }
      result[key] = entry.value;
    }
    return result;
  }

  /// Enforces per-surface component count budgets across [messages], querying
  /// existing surface state via [getSurface].
  void enforceIngestionBudgets(
    List<A2uiMessage> messages, {
    required SurfaceModel<ComponentApi>? Function(String surfaceId) getSurface,
  }) {
    final pendingComponentIds = <String, Set<String>>{};
    for (final msg in messages) {
      if (msg is CreateSurfaceMessage) {
        final comps = msg.components;
        if (comps == null) {
          pendingComponentIds[msg.surfaceId] = <String>{};
          continue;
        }
        final ids = <String>{};
        for (final comp in comps) {
          final id = comp['id']?.toString();
          if (id != null && id.isNotEmpty) {
            ids.add(id);
          }
        }
        pendingComponentIds[msg.surfaceId] = ids;
      } else if (msg is UpdateComponentsMessage) {
        final ids = pendingComponentIds.putIfAbsent(msg.surfaceId, () {
          final existingSurface = getSurface(msg.surfaceId);
          return existingSurface?.componentsModel.all
                  .map((c) => c.id)
                  .toSet() ??
              <String>{};
        });
        for (final comp in msg.components) {
          final id = comp['id']?.toString();
          if (id != null && id.isNotEmpty) {
            ids.add(id);
          }
        }
        if (ids.length > maxComponentsPerSurface) {
          throw FormatException(
            'Total component count ${ids.length} for surface '
            '"${msg.surfaceId}" exceeds maxComponentsPerSurface '
            '($maxComponentsPerSurface).',
          );
        }
      } else if (msg is DeleteSurfaceMessage) {
        pendingComponentIds[msg.surfaceId] = <String>{};
      }
    }
  }

  /// Parses an incoming stream [chunk] (`A2uiMessage`, `Map`, or JSON `String`)
  /// into normalized [A2uiMessage] instances.
  List<A2uiMessage> parseChunkToMessages(dynamic chunk) {
    if (chunk is A2uiMessage) {
      return [normalizeMessage(chunk)];
    }
    if (chunk is Map) {
      return [
        A2uiMessage.fromJson(normalizeJson(toStringKeyedMap(chunk))),
      ];
    }
    if (chunk is String) {
      if (chunk.length > maxChunkLength) {
        throw FormatException(
          'Chunk length ${chunk.length} exceeds maxChunkLength '
          '($maxChunkLength).',
        );
      }
      final trimmed = chunk.trim();
      if (trimmed.isEmpty) return const [];
      final decoded = jsonDecode(trimmed);
      if (decoded is List) {
        if (decoded.length > maxMessagesPerBatch) {
          throw FormatException(
            'Message batch length ${decoded.length} exceeds '
            'maxMessagesPerBatch ($maxMessagesPerBatch).',
          );
        }
        final messages = <A2uiMessage>[];
        for (final item in decoded) {
          if (item is! Map) {
            throw FormatException(
              'Expected JSON object in message list, got ${item.runtimeType}.',
            );
          }
          messages.add(
            A2uiMessage.fromJson(
              normalizeJson(
                toStringKeyedMap(item, context: 'message list item'),
              ),
            ),
          );
        }
        return messages;
      } else if (decoded is Map) {
        return [
          A2uiMessage.fromJson(normalizeJson(toStringKeyedMap(decoded))),
        ];
      }
    }
    return const [];
  }

  /// Normalizes protocol version tags and component maps on [msg] while
  /// enforcing [maxComponentsPerSurface].
  A2uiMessage normalizeMessage(A2uiMessage msg) {
    final version = msg.version == 'v1.0'
        ? A2uiProtocolVersion.v1_0.jsonValue
        : msg.version;
    if (msg is UpdateComponentsMessage) {
      if (msg.components.length > maxComponentsPerSurface) {
        throw FormatException(
          'Component count ${msg.components.length} for surface '
          '"${msg.surfaceId}" exceeds maxComponentsPerSurface '
          '($maxComponentsPerSurface).',
        );
      }
      final normalizedComps =
          msg.components.map(normalizeComponentMap).toList();
      return UpdateComponentsMessage(
        version: version,
        surfaceId: msg.surfaceId,
        components: normalizedComps,
      );
    }
    if (msg is CreateSurfaceMessage) {
      final comps = msg.components;
      if (comps != null && comps.length > maxComponentsPerSurface) {
        throw FormatException(
          'Component count ${comps.length} for surface '
          '"${msg.surfaceId}" exceeds maxComponentsPerSurface '
          '($maxComponentsPerSurface).',
        );
      }
      if (comps != null || version != msg.version) {
        final normalizedComps = comps?.map(normalizeComponentMap).toList();
        return CreateSurfaceMessage(
          version: version,
          surfaceId: msg.surfaceId,
          catalogId: msg.catalogId,
          theme: msg.theme,
          sendDataModel: msg.sendDataModel,
          components: normalizedComps,
          dataModel: msg.dataModel,
          metadata: msg.metadata,
        );
      }
      return msg;
    }
    if (version != msg.version) {
      if (msg is UpdateDataModelMessage) {
        return UpdateDataModelMessage(
          version: version,
          surfaceId: msg.surfaceId,
          path: msg.path,
          value: msg.value,
          hasValue: msg.hasValue,
        );
      }
      if (msg is DeleteSurfaceMessage) {
        return DeleteSurfaceMessage(
          version: version,
          surfaceId: msg.surfaceId,
        );
      }
      if (msg is CallRendererFunctionMessage) {
        return CallRendererFunctionMessage(
          version: version,
          surfaceId: msg.surfaceId,
          functionCallId: msg.functionCallId,
          callFunction: msg.callFunction,
        );
      }
      if (msg is AgentFunctionResponseMessage) {
        return AgentFunctionResponseMessage(
          version: version,
          response: msg.response,
        );
      }
    }
    return msg;
  }

  /// Normalizes a list of raw component JSON objects while enforcing
  /// [maxComponentsPerSurface].
  List<dynamic> normalizeComponentList(List<dynamic> comps) {
    if (comps.length > maxComponentsPerSurface) {
      throw FormatException(
        'Component count ${comps.length} exceeds maxComponentsPerSurface '
        '($maxComponentsPerSurface).',
      );
    }
    return comps.map((c) {
      if (c is! Map) {
        throw FormatException(
          'Expected component JSON object, got ${c.runtimeType}.',
        );
      }
      return normalizeComponentMap(
        toStringKeyedMap(c, context: 'component'),
      );
    }).toList();
  }

  /// Normalizes a raw wire-level JSON message envelope before decoding.
  Map<String, dynamic> normalizeJson(Map<String, dynamic> json) {
    var normalized = json;
    if (normalized['version'] == 'v1.0') {
      normalized = {
        ...normalized,
        'version': A2uiProtocolVersion.v1_0.jsonValue,
      };
    }
    if (normalized.containsKey('updateComponents')) {
      final update = normalized['updateComponents'];
      if (update != null && update is! Map) {
        throw FormatException(
          'Expected JSON object for updateComponents, '
          'got ${update.runtimeType}.',
        );
      }
      if (update is Map) {
        final updateMap = toStringKeyedMap(
          update,
          context: 'updateComponents',
        );
        if (updateMap.containsKey('components')) {
          final comps = updateMap['components'];
          if (comps != null && comps is! List) {
            throw FormatException(
              'Expected components list in updateComponents, '
              'got ${comps.runtimeType}.',
            );
          }
          if (comps is List) {
            return {
              ...normalized,
              'updateComponents': {
                ...updateMap,
                'components': normalizeComponentList(comps),
              },
            };
          }
        }
      }
    }
    if (normalized.containsKey('createSurface')) {
      final create = normalized['createSurface'];
      if (create != null && create is! Map) {
        throw FormatException(
          'Expected JSON object for createSurface, got ${create.runtimeType}.',
        );
      }
      if (create is Map) {
        final createMap = toStringKeyedMap(
          create,
          context: 'createSurface',
        );
        if (createMap.containsKey('components')) {
          final comps = createMap['components'];
          if (comps != null && comps is! List) {
            throw FormatException(
              'Expected components list in createSurface, '
              'got ${comps.runtimeType}.',
            );
          }
          if (comps is List) {
            return {
              ...normalized,
              'createSurface': {
                ...createMap,
                'components': normalizeComponentList(comps),
              },
            };
          }
        }
      }
    }
    return normalized;
  }

  /// Normalizes a single component map, flattening nested `properties` without
  /// letting nested entries overwrite top-level component keys.
  Map<String, dynamic> normalizeComponentMap(Map<String, dynamic> comp) {
    var result = comp;
    if (comp.containsKey('properties')) {
      final rawProps = comp['properties'];
      if (rawProps != null && rawProps is! Map) {
        throw FormatException(
          'Expected JSON object for component properties, '
          'got ${rawProps.runtimeType}.',
        );
      }
      if (rawProps is Map) {
        final props = toStringKeyedMap(
          rawProps,
          context: 'component properties',
        );
        final copy = Map<String, dynamic>.from(comp)..remove('properties');
        result = {...props, ...copy};
      }
    }
    if (result.containsKey('child')) {
      final child = result['child'];
      if (child is Map &&
          child.containsKey('id') &&
          !child.containsKey('path') &&
          !child.containsKey('@path')) {
        result = {
          ...result,
          'child': child['id'],
        };
      }
    }
    if (result.containsKey('children')) {
      final children = result['children'];
      if (children is List) {
        final normalizedChildren = children.map((c) {
          if (c is Map && c.containsKey('id')) {
            return c['id'];
          }
          return c;
        }).toList();
        result = {
          ...result,
          'children': normalizedChildren,
        };
      }
    }
    if (result.containsKey('action')) {
      final action = result['action'];
      if (action is Map) {
        if (!action.containsKey('event') &&
            !action.containsKey('functionCall')) {
          result = {
            ...result,
            'action': {
              'event': action,
            },
          };
        }
      } else if (action is String) {
        result = {
          ...result,
          'action': {
            'event': {'name': action},
          },
        };
      }
    }
    return result;
  }
}
