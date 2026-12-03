import 'dart:math';

import 'package:flutter/foundation.dart';

/// A conversation: two colleagues, or a named group.
@immutable
class ChatThread {
  const ChatThread({
    required this.id,
    required this.isGroup,
    required this.members,
    required this.createdAt,
    this.title,
    this.otherUser,
    this.lastAt,
    this.lastPreview,
    this.lastSender,
    this.lastKind,
    this.unread = 0,
    this.muted = false,
    this.isAdmin = false,
    this.othersReadAt,
  });

  final String id;
  final bool isGroup;

  /// Group name (groups only).
  final String? title;

  /// The other person in a one-to-one chat.
  final String? otherUser;
  final List<String> members;
  final DateTime createdAt;
  final DateTime? lastAt;
  final String? lastPreview;
  final String? lastSender;
  final String? lastKind;

  /// Messages from others since I last opened it.
  final int unread;
  final bool muted;

  /// I can add people and rename (groups).
  final bool isAdmin;

  /// When the slowest other member last read it — my last message is
  /// "read" once this passes it.
  final DateTime? othersReadAt;

  DateTime get sortAt => lastAt ?? createdAt;

  ChatThread copyWith({
    int? unread,
    bool? muted,
    DateTime? lastAt,
    String? lastPreview,
    String? lastSender,
    String? lastKind,
  }) =>
      ChatThread(
        id: id,
        isGroup: isGroup,
        members: members,
        createdAt: createdAt,
        title: title,
        otherUser: otherUser,
        lastAt: lastAt ?? this.lastAt,
        lastPreview: lastPreview ?? this.lastPreview,
        lastSender: lastSender ?? this.lastSender,
        lastKind: lastKind ?? this.lastKind,
        unread: unread ?? this.unread,
        muted: muted ?? this.muted,
        isAdmin: isAdmin,
        othersReadAt: othersReadAt,
      );
}

enum ChatKind {
  text,
  photo,
  system;

  static ChatKind from(Object? v) =>
      ChatKind.values.where((k) => k.name == v).firstOrNull ?? ChatKind.text;
}

/// Where a message I wrote is on its way.
enum SendState { sending, sent, failed }

@immutable
class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.threadId,
    required this.kind,
    required this.body,
    required this.createdAt,
    this.sender,
    this.photoPath,
    this.replyTo,
    this.deletedAt,
    this.state = SendState.sent,
    this.localPhoto,
  });

  final String id;
  final String threadId;
  final String? sender;
  final ChatKind kind;
  final String body;
  final String? photoPath;
  final String? replyTo;
  final DateTime createdAt;
  final DateTime? deletedAt;

  /// Only for messages written on this device.
  final SendState state;

  /// The picked file, shown while the photo uploads.
  final String? localPhoto;

  bool get deleted => deletedAt != null;

  ChatMessage copyWith({
    SendState? state,
    DateTime? createdAt,
    String? photoPath,
  }) =>
      ChatMessage(
        id: id,
        threadId: threadId,
        sender: sender,
        kind: kind,
        body: body,
        photoPath: photoPath ?? this.photoPath,
        replyTo: replyTo,
        createdAt: createdAt ?? this.createdAt,
        deletedAt: deletedAt,
        state: state ?? this.state,
        localPhoto: localPhoto,
      );

  static ChatMessage fromRow(Map<String, dynamic> r) => ChatMessage(
        id: r['id'] as String,
        threadId: r['thread_id'] as String,
        sender: r['sender'] as String?,
        kind: ChatKind.from(r['kind']),
        body: r['body'] as String? ?? '',
        photoPath: r['photo_path'] as String?,
        replyTo: r['reply_to'] as String?,
        createdAt: DateTime.parse(r['created_at'] as String).toLocal(),
        deletedAt: r['deleted_at'] == null
            ? null
            : DateTime.parse(r['deleted_at'] as String).toLocal(),
      );
}

/// Someone in a chat, and how far they've read.
@immutable
class ChatMember {
  const ChatMember({
    required this.userId,
    required this.isAdmin,
    required this.lastReadAt,
    required this.joinedAt,
  });

  final String userId;
  final bool isAdmin;
  final DateTime lastReadAt;
  final DateTime joinedAt;

  static ChatMember fromRow(Map<String, dynamic> r) => ChatMember(
        userId: r['user_id'] as String,
        isAdmin: r['is_admin'] as bool? ?? false,
        lastReadAt: DateTime.parse(r['last_read_at'] as String).toLocal(),
        joinedAt: DateTime.parse(r['joined_at'] as String).toLocal(),
      );
}

/// A random (v4) id, so a message has its id before it reaches the server
/// and isn't shown twice when it comes back over the live connection.
String newId() {
  final r = Random.secure();
  final b = List<int>.generate(16, (_) => r.nextInt(256));
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-'
      '${h.substring(16, 20)}-${h.substring(20)}';
}
