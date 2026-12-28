enum ChatRole { teacher, parent, student }

extension ChatRoleConfig on ChatRole {
  String get groupTabLabel {
    switch (this) {
      case ChatRole.parent:
        return 'Teachers';
      case ChatRole.student:
        return 'Groups';
      case ChatRole.teacher:
        return 'Group';
    }
  }

  String get frequentSectionLabel {
    switch (this) {
      case ChatRole.parent:
        return 'Subject Teachers';
      case ChatRole.student:
        return 'My Teachers';
      case ChatRole.teacher:
        return 'Frequently Chat';
    }
  }

  String get recentSectionLabel {
    switch (this) {
      case ChatRole.parent:
        return 'Recent Teachers';
      case ChatRole.student:
        return 'Recent Chats';
      case ChatRole.teacher:
        return 'Recent Chats';
    }
  }

  /// Everyone can start a conversation. Students are offered (and the server
  /// only allows) the teachers of their own classes.
  bool get canComposeNewChat => true;

  String get composeTitle =>
      this == ChatRole.student ? 'Message a Teacher' : 'Send To';

  String get noContactsLabel => this == ChatRole.student
      ? 'No teachers yet. Your teachers appear here once you are enrolled in their class.'
      : 'No contacts found';

  String get accessDeniedLabel {
    switch (this) {
      case ChatRole.student:
        return 'You can only message your own teachers.';
      case ChatRole.parent:
        return "You can only message your child's teachers.";
      case ChatRole.teacher:
        return 'Access denied. You can only message students in your classes.';
    }
  }
}
