import 'package:flutter/material.dart';
import 'package:mobi_app/utility/board.dart';
import 'package:mobi_app/utility/models.dart';
import 'package:mobi_app/utility/ride_composer.dart';
import 'package:url_launcher/url_launcher.dart';

class RideBoardScreen extends StatefulWidget {
  const RideBoardScreen({
    super.key,
    required this.settings,
    required this.board,
  });
  final UtilitySettings settings;
  final RideBoard board;
  @override
  State<RideBoardScreen> createState() => _RidesState();
}

class _RidesState extends State<RideBoardScreen> {
  bool mine = false;
  final withdrawing = <String>{};
  late Future<List<RidePost>> posts;
  String get country => widget.settings.country!;

  @override
  void initState() {
    super.initState();
    posts = loadPosts();
  }

  Future<List<RidePost>> loadPosts() => Future<List<RidePost>>.sync(
    () => mine ? widget.board.mine(country) : widget.board.browse(country),
  );

  void reload() {
    final pending = loadPosts();
    setState(() {
      posts = pending;
    });
  }

  void notify(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  Future<void> remove(RidePost post) async {
    if (withdrawing.contains(post.id)) return;
    setState(() => withdrawing.add(post.id));
    try {
      await widget.board.withdraw(post.id);
      if (mounted) reload();
    } on Object {
      notify('Could not confirm withdrawal. Try again.');
    } finally {
      if (mounted) setState(() => withdrawing.remove(post.id));
    }
  }

  Future<void> openChat(RidePost post) async {
    try {
      if (await launchUrl(
        whatsappLink(post.whatsapp),
        mode: LaunchMode.externalApplication,
      )) {
        return;
      }
    } on Exception {
      // No browser or supported app on this device.
    }
    notify('Could not open WhatsApp on this device.');
  }

  Future<void> compose() async {
    final s = widget.settings;
    if (s.whatsapp.isEmpty || (!s.driver && !s.passenger)) {
      notify('Add a WhatsApp number and choose a role in Setup to post.');
      return;
    }
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => RideComposer(settings: s, board: widget.board),
    );
    if (result == true && mounted) reload();
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Padding(
        padding: const EdgeInsets.all(12),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            ChoiceChip(
              label: const Text('Browse'),
              selected: !mine,
              onSelected: (_) {
                mine = false;
                reload();
              },
            ),
            ChoiceChip(
              label: const Text('My posts'),
              selected: mine,
              onSelected: (_) {
                mine = true;
                reload();
              },
            ),
            FilledButton(
              onPressed: compose,
              child: const Text('New ride post'),
            ),
          ],
        ),
      ),
      Expanded(
        child: FutureBuilder(
          future: posts,
          builder: (context, state) {
            if (state.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            final rows = state.data;
            if (rows == null) {
              return Center(
                child: TextButton(
                  onPressed: reload,
                  child: const Text('Ride board unavailable. Retry'),
                ),
              );
            }
            return ListView(
              children: [
                if (rows.isEmpty)
                  const ListTile(title: Text('No ride posts yet.')),
                for (final post in rows)
                  ListTile(
                    title: Text('${post.from} → ${post.to}'),
                    subtitle: Text(
                      [
                        post.offering
                            ? (post.regular
                                  ? 'Regular driver offering a ride'
                                  : 'One-off ride offer')
                            : 'Passenger looking for a ride',
                        MaterialLocalizations.of(
                          context,
                        ).formatShortDate(post.when),
                        MaterialLocalizations.of(
                          context,
                        ).formatTimeOfDay(TimeOfDay.fromDateTime(post.when)),
                      ].join(' · '),
                    ),
                    trailing: mine
                        ? TextButton(
                            onPressed: withdrawing.contains(post.id)
                                ? null
                                : () => remove(post),
                            child: Text(
                              withdrawing.contains(post.id)
                                  ? 'Withdrawing…'
                                  : 'Withdraw',
                            ),
                          )
                        : TextButton(
                            onPressed: () => openChat(post),
                            child: const Text('WhatsApp'),
                          ),
                  ),
              ],
            );
          },
        ),
      ),
    ],
  );
}
