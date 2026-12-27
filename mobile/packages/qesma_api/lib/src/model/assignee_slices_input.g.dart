// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'assignee_slices_input.dart';

// **************************************************************************
// BuiltValueGenerator
// **************************************************************************

class _$AssigneeSlicesInput extends AssigneeSlicesInput {
  @override
  final String memberId;
  @override
  final int slices;

  factory _$AssigneeSlicesInput(
          [void Function(AssigneeSlicesInputBuilder)? updates]) =>
      (AssigneeSlicesInputBuilder()..update(updates))._build();

  _$AssigneeSlicesInput._({required this.memberId, required this.slices})
      : super._();
  @override
  AssigneeSlicesInput rebuild(
          void Function(AssigneeSlicesInputBuilder) updates) =>
      (toBuilder()..update(updates)).build();

  @override
  AssigneeSlicesInputBuilder toBuilder() =>
      AssigneeSlicesInputBuilder()..replace(this);

  @override
  bool operator ==(Object other) {
    if (identical(other, this)) return true;
    return other is AssigneeSlicesInput &&
        memberId == other.memberId &&
        slices == other.slices;
  }

  @override
  int get hashCode {
    var _$hash = 0;
    _$hash = $jc(_$hash, memberId.hashCode);
    _$hash = $jc(_$hash, slices.hashCode);
    _$hash = $jf(_$hash);
    return _$hash;
  }

  @override
  String toString() {
    return (newBuiltValueToStringHelper(r'AssigneeSlicesInput')
          ..add('memberId', memberId)
          ..add('slices', slices))
        .toString();
  }
}

class AssigneeSlicesInputBuilder
    implements Builder<AssigneeSlicesInput, AssigneeSlicesInputBuilder> {
  _$AssigneeSlicesInput? _$v;

  String? _memberId;
  String? get memberId => _$this._memberId;
  set memberId(String? memberId) => _$this._memberId = memberId;

  int? _slices;
  int? get slices => _$this._slices;
  set slices(int? slices) => _$this._slices = slices;

  AssigneeSlicesInputBuilder() {
    AssigneeSlicesInput._defaults(this);
  }

  AssigneeSlicesInputBuilder get _$this {
    final $v = _$v;
    if ($v != null) {
      _memberId = $v.memberId;
      _slices = $v.slices;
      _$v = null;
    }
    return this;
  }

  @override
  void replace(AssigneeSlicesInput other) {
    _$v = other as _$AssigneeSlicesInput;
  }

  @override
  void update(void Function(AssigneeSlicesInputBuilder)? updates) {
    if (updates != null) updates(this);
  }

  @override
  AssigneeSlicesInput build() => _build();

  _$AssigneeSlicesInput _build() {
    final _$result = _$v ??
        _$AssigneeSlicesInput._(
          memberId: BuiltValueNullFieldError.checkNotNull(
              memberId, r'AssigneeSlicesInput', 'memberId'),
          slices: BuiltValueNullFieldError.checkNotNull(
              slices, r'AssigneeSlicesInput', 'slices'),
        );
    replace(_$result);
    return _$result;
  }
}

// ignore_for_file: deprecated_member_use_from_same_package,type=lint
