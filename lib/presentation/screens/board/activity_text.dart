import '../../../core/utils/time_ago.dart';
import '../../../data/models/models.dart';

String describeActivity(Activity activity, {bool withTime = false}) {
  final who = activity.user?.displayLabel ?? 'Someone';
  final what = switch (activity.actionType) {
    'goal_completed' => 'completed a goal',
    'member_joined' => 'joined the board',
    'member_left' => 'left the board',
    'reaction' => 'reacted to a goal',
    _ => 'updated the board',
  };
  return withTime
      ? '$who $what, ${timeAgo(activity.createdAt)}'
      : '$who $what';
}
