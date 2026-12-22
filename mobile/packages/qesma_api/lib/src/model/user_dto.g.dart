// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'user_dto.dart';

// **************************************************************************
// BuiltValueGenerator
// **************************************************************************

class _$UserDto extends UserDto {
  @override
  final String? avatarKey;
  @override
  final String displayName;
  @override
  final String? email;
  @override
  final bool emailVerified;
  @override
  final bool hasPassword;
  @override
  final String id;
  @override
  final bool notificationsEnabled;
  @override
  final String? username;

  factory _$UserDto([void Function(UserDtoBuilder)? updates]) =>
      (UserDtoBuilder()..update(updates))._build();

  _$UserDto._(
      {this.avatarKey,
      required this.displayName,
      this.email,
      required this.emailVerified,
      required this.hasPassword,
      required this.id,
      required this.notificationsEnabled,
      this.username})
      : super._();
  @override
  UserDto rebuild(void Function(UserDtoBuilder) updates) =>
      (toBuilder()..update(updates)).build();

  @override
  UserDtoBuilder toBuilder() => UserDtoBuilder()..replace(this);

  @override
  bool operator ==(Object other) {
    if (identical(other, this)) return true;
    return other is UserDto &&
        avatarKey == other.avatarKey &&
        displayName == other.displayName &&
        email == other.email &&
        emailVerified == other.emailVerified &&
        hasPassword == other.hasPassword &&
        id == other.id &&
        notificationsEnabled == other.notificationsEnabled &&
        username == other.username;
  }

  @override
  int get hashCode {
    var _$hash = 0;
    _$hash = $jc(_$hash, avatarKey.hashCode);
    _$hash = $jc(_$hash, displayName.hashCode);
    _$hash = $jc(_$hash, email.hashCode);
    _$hash = $jc(_$hash, emailVerified.hashCode);
    _$hash = $jc(_$hash, hasPassword.hashCode);
    _$hash = $jc(_$hash, id.hashCode);
    _$hash = $jc(_$hash, notificationsEnabled.hashCode);
    _$hash = $jc(_$hash, username.hashCode);
    _$hash = $jf(_$hash);
    return _$hash;
  }

  @override
  String toString() {
    return (newBuiltValueToStringHelper(r'UserDto')
          ..add('avatarKey', avatarKey)
          ..add('displayName', displayName)
          ..add('email', email)
          ..add('emailVerified', emailVerified)
          ..add('hasPassword', hasPassword)
          ..add('id', id)
          ..add('notificationsEnabled', notificationsEnabled)
          ..add('username', username))
        .toString();
  }
}

class UserDtoBuilder implements Builder<UserDto, UserDtoBuilder> {
  _$UserDto? _$v;

  String? _avatarKey;
  String? get avatarKey => _$this._avatarKey;
  set avatarKey(String? avatarKey) => _$this._avatarKey = avatarKey;

  String? _displayName;
  String? get displayName => _$this._displayName;
  set displayName(String? displayName) => _$this._displayName = displayName;

  String? _email;
  String? get email => _$this._email;
  set email(String? email) => _$this._email = email;

  bool? _emailVerified;
  bool? get emailVerified => _$this._emailVerified;
  set emailVerified(bool? emailVerified) =>
      _$this._emailVerified = emailVerified;

  bool? _hasPassword;
  bool? get hasPassword => _$this._hasPassword;
  set hasPassword(bool? hasPassword) => _$this._hasPassword = hasPassword;

  String? _id;
  String? get id => _$this._id;
  set id(String? id) => _$this._id = id;

  bool? _notificationsEnabled;
  bool? get notificationsEnabled => _$this._notificationsEnabled;
  set notificationsEnabled(bool? notificationsEnabled) =>
      _$this._notificationsEnabled = notificationsEnabled;

  String? _username;
  String? get username => _$this._username;
  set username(String? username) => _$this._username = username;

  UserDtoBuilder() {
    UserDto._defaults(this);
  }

  UserDtoBuilder get _$this {
    final $v = _$v;
    if ($v != null) {
      _avatarKey = $v.avatarKey;
      _displayName = $v.displayName;
      _email = $v.email;
      _emailVerified = $v.emailVerified;
      _hasPassword = $v.hasPassword;
      _id = $v.id;
      _notificationsEnabled = $v.notificationsEnabled;
      _username = $v.username;
      _$v = null;
    }
    return this;
  }

  @override
  void replace(UserDto other) {
    _$v = other as _$UserDto;
  }

  @override
  void update(void Function(UserDtoBuilder)? updates) {
    if (updates != null) updates(this);
  }

  @override
  UserDto build() => _build();

  _$UserDto _build() {
    final _$result = _$v ??
        _$UserDto._(
          avatarKey: avatarKey,
          displayName: BuiltValueNullFieldError.checkNotNull(
              displayName, r'UserDto', 'displayName'),
          email: email,
          emailVerified: BuiltValueNullFieldError.checkNotNull(
              emailVerified, r'UserDto', 'emailVerified'),
          hasPassword: BuiltValueNullFieldError.checkNotNull(
              hasPassword, r'UserDto', 'hasPassword'),
          id: BuiltValueNullFieldError.checkNotNull(id, r'UserDto', 'id'),
          notificationsEnabled: BuiltValueNullFieldError.checkNotNull(
              notificationsEnabled, r'UserDto', 'notificationsEnabled'),
          username: username,
        );
    replace(_$result);
    return _$result;
  }
}

// ignore_for_file: deprecated_member_use_from_same_package,type=lint
