import 'package:equatable/equatable.dart';

abstract class NavigationEvent extends Equatable {
  const NavigationEvent();

  @override
  List<Object> get props => [];
}

class TabChangedEvent extends NavigationEvent {
  final int tabIndex;

  const TabChangedEvent(this.tabIndex);

  @override
  List<Object> get props => [tabIndex];
}

class UpdateUnreadMessagesCountEvent extends NavigationEvent {
  final int count;

  const UpdateUnreadMessagesCountEvent(this.count);

  @override
  List<Object> get props => [count];
}
