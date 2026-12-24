import 'package:flutter/material.dart';
import '../core/app_state.dart';
import '../core/api/json_codec.dart';
import '../features/discovery/catalog_mappers.dart';
import '../screens/companion_detail_screen.dart';
import '../screens/service_detail_screen.dart';
import 'origin_ui.dart';

class PlayerHomeUpdates extends StatefulWidget {
  const PlayerHomeUpdates({super.key, required this.state});
  final ClubState state;
  @override
  State<PlayerHomeUpdates> createState() => _UpdatesState();
}

class _UpdatesState extends State<PlayerHomeUpdates> {
  late Future<List<Map<String, dynamic>>> rankings = widget.state.playerLibrary
      .rankings();
  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    return Column(
      children: [
        for (final b in state.banners.where(
          (b) => b.title.isNotEmpty || b.content.isNotEmpty,
        ))
          ListTile(
            title: Text(b.title),
            subtitle: b.content.isEmpty ? null : Text(b.content),
            onTap: b.targetId.isEmpty
                ? null
                : switch (b.jumpType) {
                    'SERVICE_DETAIL' => () => pushScreen(
                      context,
                      ServiceDetailScreen(
                        service: mapCatalogService({
                          'id': b.targetId,
                          'displayName': b.title,
                        }),
                      ),
                    ),
                    'PLAYMATE_PROFILE' => () => pushScreen(
                      context,
                      CompanionDetailScreen(
                        companion: mapPlaymate({
                          'playmateProfileId': b.targetId,
                          'nickname': b.title,
                        }),
                      ),
                    ),
                    _ => null,
                  },
          ),
        FutureBuilder<List<Map<String, dynamic>>>(
          future: rankings,
          builder: (context, snap) {
            if (snap.hasError) {
              return TextButton(
                onPressed: () =>
                    setState(() => rankings = state.playerLibrary.rankings()),
                child: const Text('重新加载俱乐部榜单'),
              );
            }
            return Column(
              children: [
                for (final board in snap.data ?? <Map<String, dynamic>>[])
                  ExpansionTile(
                    title: Text(
                      '${asString(board['trackName'])} · ${asString(board['periodName'])}',
                    ),
                    children: [
                      for (final row
                          in (board['rows'] as List).whereType<Map>().map(
                            asJsonMap,
                          ))
                        ListTile(
                          leading: Text(asString(row['publicRank'])),
                          title: Text(asString(row['displayName'])),
                          trailing: Text(
                            asString(
                              row['metricText'],
                              asString(row['tierName']),
                            ),
                          ),
                        ),
                    ],
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}
