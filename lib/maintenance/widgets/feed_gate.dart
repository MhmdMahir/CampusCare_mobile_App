import 'package:flutter/material.dart';

import '../view_models/task_feed_view_model.dart';
import 'message_view.dart';

class FeedGate extends StatelessWidget {
  const FeedGate({super.key, required this.feed, required this.builder});

  final TaskFeedViewModel feed;
  final WidgetBuilder builder;

  @override
  Widget build(BuildContext context) {
    final waitingForFirstSync = feed.needsFirstSync &&
        (feed.syncing || (feed.online && feed.error == null));
    if (!feed.hasLoaded || waitingForFirstSync) {
      return const Center(child: CircularProgressIndicator());
    }
    if (feed.needsFirstSync) {
      return MessageView(
        icon: Icons.cloud_off,
        title: 'Your tasks aren\'t on this device yet',
        message: feed.bannerMessage ??
            'Connect to the internet once to download your tasks.',
        actionLabel: 'Try again',
        onAction: feed.retry,
      );
    }
    return builder(context);
  }
}
