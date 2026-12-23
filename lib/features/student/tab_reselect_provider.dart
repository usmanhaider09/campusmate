import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Fired when the student taps a bottom tab that is already selected.
/// [index] is the tab (0 = Home) and [count] changes on every tap, so
/// listeners are notified even for repeated taps on the same tab.
typedef TabReselect = ({int index, int count});

class TabReselectNotifier extends Notifier<TabReselect> {
  @override
  TabReselect build() => (index: -1, count: 0);

  void fire(int index) => state = (index: index, count: state.count + 1);
}

final tabReselectProvider = NotifierProvider<TabReselectNotifier, TabReselect>(
  TabReselectNotifier.new,
);
