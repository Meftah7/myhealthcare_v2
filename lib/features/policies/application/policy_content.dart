library;

import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum PolicyKind { terms, privacy }

enum PolicyBlockType { heading, paragraph, bullet }

class PolicyBlock {
  const PolicyBlock(this.type, this.text);
  final PolicyBlockType type;
  final String text;
}

class PolicyDocument {
  const PolicyDocument({
    required this.title,
    required this.blocks,
    required this.approved,
    required this.version,
    required this.lastUpdated,
    required this.unresolved,
  });

  final String title;
  final List<PolicyBlock> blocks;

  final bool approved;
  final String version;
  final String lastUpdated;

  final List<String> unresolved;
}

({String title, List<PolicyBlock> blocks}) parsePolicyMarkdown(String source) {
  var title = '';
  final blocks = <PolicyBlock>[];
  final paragraph = StringBuffer();
  void flush() {
    if (paragraph.isNotEmpty) {
      blocks.add(PolicyBlock(PolicyBlockType.paragraph, paragraph.toString()));
      paragraph.clear();
    }
  }

  for (final raw in const LineSplitter().convert(source)) {
    final line = raw.trim();
    if (line.isEmpty) {
      flush();
    } else if (line.startsWith('# ')) {
      flush();
      title = line.substring(2).trim();
    } else if (line.startsWith('## ')) {
      flush();
      blocks.add(
        PolicyBlock(PolicyBlockType.heading, line.substring(3).trim()),
      );
    } else if (line.startsWith('- ')) {
      flush();
      blocks.add(PolicyBlock(PolicyBlockType.bullet, line.substring(2).trim()));
    } else {
      if (paragraph.isNotEmpty) paragraph.write(' ');
      paragraph.write(line);
    }
  }
  flush();
  return (title: title, blocks: blocks);
}

Future<PolicyDocument> loadPolicy(
  AssetBundle bundle,
  PolicyKind kind,
  String languageCode,
) async {
  final config =
      jsonDecode(await bundle.loadString('assets/policies/policies.json'))
          as Map<String, dynamic>;
  final docs = (config['documents'] as Map)[kind.name] as Map;
  final path = (docs[languageCode] ?? docs['en']) as String;
  final parsed = parsePolicyMarkdown(await bundle.loadString(path));
  final unresolvedByLang = config['unresolved'] as Map?;
  final unresolved =
      (unresolvedByLang?[languageCode] ?? unresolvedByLang?['en']) as List?;
  return PolicyDocument(
    title: parsed.title,
    blocks: parsed.blocks,
    approved: config['status'] == 'approved',
    version: '${config['version'] ?? ''}',
    lastUpdated: '${config['lastUpdated'] ?? ''}',
    unresolved: [for (final u in unresolved ?? const []) '$u'],
  );
}

final policyProvider = FutureProvider.autoDispose
    .family<PolicyDocument, (PolicyKind, String)>(
      (ref, key) => loadPolicy(rootBundle, key.$1, key.$2),
    );
