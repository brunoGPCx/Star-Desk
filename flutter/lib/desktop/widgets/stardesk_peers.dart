import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../common.dart';
import '../../common/formatter/id_formatter.dart';
import '../../models/model.dart';
import '../../models/peer_model.dart';
import '../../models/platform_model.dart';

/// Star Desk home lists, AnyDesk style: recent computers with a picture of
/// their desktop, and the favorited ones in their own section below.
class StarDeskPeers extends StatefulWidget {
  const StarDeskPeers({Key? key}) : super(key: key);

  @override
  State<StarDeskPeers> createState() => _StarDeskPeersState();
}

class _StarDeskPeersState extends State<StarDeskPeers> {
  @override
  void initState() {
    super.initState();
    bind.mainLoadRecentPeers();
    bind.mainLoadFavPeers();
    gFFI.recentPeersModel.addListener(_queryOnlines);
  }

  @override
  void dispose() {
    gFFI.recentPeersModel.removeListener(_queryOnlines);
    super.dispose();
  }

  String _lastQueried = '';

  void _queryOnlines() {
    final ids = gFFI.recentPeersModel.peers.map((e) => e.id).toList();
    final key = ids.join(',');
    if (ids.isNotEmpty && key != _lastQueried) {
      _lastQueried = key;
      bind.queryOnlines(ids: ids);
    }
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: gFFI.recentPeersModel),
      ],
      child: Consumer<Peers>(builder: (context, recent, _) {
        return ChangeNotifierProvider.value(
          value: gFFI.favoritePeersModel,
          child: Consumer<Peers>(builder: (context, fav, _) {
            final favIds = fav.peers.map((e) => e.id).toSet();
            final online = {
              for (final p in recent.peers) p.id: p.online,
            };
            return SingleChildScrollView(
              padding: const EdgeInsets.only(right: 16, bottom: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _sectionTitle(context, 'RECENTES'),
                  recent.peers.isEmpty
                      ? _empty(context,
                          'Os computadores que você acessar aparecem aqui.')
                      : _grid(recent.peers, favIds, online),
                  const SizedBox(height: 24),
                  _sectionTitle(context, 'FAVORITOS'),
                  fav.peers.isEmpty
                      ? _empty(context,
                          'Clique na estrela de um computador para ele aparecer aqui.')
                      : _grid(fav.peers, favIds, online),
                ],
              ),
            );
          }),
        );
      }),
    );
  }

  Widget _sectionTitle(BuildContext context, String text) {
    final textColor = Theme.of(context).textTheme.titleLarge?.color;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(text,
          style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.6,
              color: textColor?.withOpacity(0.5))),
    );
  }

  Widget _empty(BuildContext context, String text) {
    final textColor = Theme.of(context).textTheme.titleLarge?.color;
    return Container(
      height: 56,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: textColor!.withOpacity(0.12)),
      ),
      child: Text(text,
          style: TextStyle(fontSize: 12.5, color: textColor.withOpacity(0.55))),
    );
  }

  Widget _grid(List<Peer> peers, Set<String> favIds, Map<String, bool> online) {
    return Wrap(
      spacing: 14,
      runSpacing: 14,
      children: peers
          .map((p) => _StarDeskPeerCard(
                peer: p,
                isFav: favIds.contains(p.id),
                online: online[p.id] ?? p.online,
              ))
          .toList(),
    );
  }
}

class _StarDeskPeerCard extends StatefulWidget {
  final Peer peer;
  final bool isFav;
  final bool online;

  const _StarDeskPeerCard(
      {Key? key, required this.peer, required this.isFav, required this.online})
      : super(key: key);

  @override
  State<_StarDeskPeerCard> createState() => _StarDeskPeerCardState();
}

class _StarDeskPeerCardState extends State<_StarDeskPeerCard> {
  bool _hover = false;

  String get _name {
    final p = widget.peer;
    if (p.alias.isNotEmpty) return p.alias;
    if (p.hostname.isNotEmpty) return p.hostname;
    return formatID(p.id);
  }

  Widget _thumbnail(Color textColor) {
    final dir = bind.mainGetLocalOption(key: 'stardesk-thumb-dir');
    if (dir.isNotEmpty) {
      final file = File('$dir${Platform.pathSeparator}${widget.peer.id}.jpg');
      try {
        if (file.existsSync()) {
          return Image.memory(file.readAsBytesSync(),
              fit: BoxFit.cover, gaplessPlayback: true);
        }
      } catch (_) {}
    }
    return Center(
        child: Icon(Icons.desktop_windows_outlined,
            size: 34, color: textColor.withOpacity(0.35)));
  }

  Future<void> _toggleFav() async {
    final favs = (await bind.mainGetFav()).toList();
    if (widget.isFav) {
      favs.remove(widget.peer.id);
    } else if (!favs.contains(widget.peer.id)) {
      favs.add(widget.peer.id);
    }
    await bind.mainStoreFav(favs: favs);
    bind.mainLoadFavPeers();
  }

  @override
  Widget build(BuildContext context) {
    final textColor =
        Theme.of(context).textTheme.titleLarge?.color ?? Colors.white;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final border = _hover || widget.isFav
        ? textColor.withOpacity(0.35)
        : textColor.withOpacity(0.12);
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: () => connect(context, widget.peer.id),
        child: Container(
          width: 220,
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF0B0C0F) : Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: border),
            boxShadow: isDark && (_hover || widget.isFav)
                ? [BoxShadow(color: Colors.white.withOpacity(0.06), blurRadius: 14)]
                : null,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  height: 120,
                  width: double.infinity,
                  color: isDark ? const Color(0xFF15161A) : const Color(0xFFF0F0F2),
                  child: _thumbnail(textColor),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: textColor)),
                        const SizedBox(height: 2),
                        Text(formatID(widget.peer.id),
                            style: TextStyle(
                                fontSize: 11.5,
                                letterSpacing: 0.6,
                                color: textColor.withOpacity(0.55))),
                      ],
                    ),
                  ),
                  Tooltip(
                    message: widget.isFav
                        ? 'Tirar dos favoritos'
                        : 'Adicionar aos favoritos',
                    child: InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: _toggleFav,
                      child: Padding(
                        padding: const EdgeInsets.all(6),
                        child: Icon(
                            widget.isFav
                                ? Icons.star_rounded
                                : Icons.star_outline_rounded,
                            size: 20,
                            color: widget.isFav
                                ? textColor
                                : textColor.withOpacity(0.45)),
                      ),
                    ),
                  ),
                  Container(
                    width: 7,
                    height: 7,
                    margin: const EdgeInsets.only(left: 4, right: 2),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: widget.online
                          ? const Color(0xFF22C55E)
                          : textColor.withOpacity(0.25),
                      boxShadow: widget.online
                          ? [
                              BoxShadow(
                                  color: const Color(0xFF22C55E).withOpacity(0.6),
                                  blurRadius: 6)
                            ]
                          : null,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
