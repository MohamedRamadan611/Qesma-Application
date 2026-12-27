// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'assignee_slices_view.dart';

// **************************************************************************
// BuiltValueGenerator
// **************************************************************************

class _$AssigneeSlicesView extends AssigneeSlicesView {
  @override
  final String memberId;
  @override
  final int slices;

  factory _$AssigneeSlicesView(
          [void Function(AssigneeSlicesViewBuilder)? updates]) =>
      (AssigneeSlicesViewBuilder()..update(updates))._build();

  _$AssigneeSlicesView._({required this.memberId, required this.slices})
      : super._();
  @override
  AssigneeSlicesView rebuild(
          void Function(AssigneeSlicesViewBuilder) updates) =>
      (toBuilder()..update(updates)).build();

  @override
  AssigneeSlicesViewBuilder toBuilder() =>
      AssigneeSlicesViewBuilder()..replace(this);

  @override
  bool operator ==(Object other) {
    if (identical(other, this)) return true;
    return other is AssigneeSlicesView &&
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
    return (newBuiltValueToStringHelper(r'AssigneeSlicesView')
          ..add('memberId', memberId)
          ..add('slices', slices))
        .toString();
  }
}

class AssigneeSlicesViewBuilder
    implements Builder<AssigneeSlicesView, AssigneeSlicesViewBuilder> {
  _$AssigneeSlicesView? _$v;

  String? _memberId;
  String? get memberId => _$this._memberId;
  set memberId(String? memberId) => _$this._memberId = memberId;

  int? _slices;
  int? get slices => _$this._slices;
  set slices(int? slices) => _$this._slices = slices;

  AssigneeSlicesViewBuilder() {
    AssigneeSlicesView._defaults(this);
  }

  AssigneeSlicesViewBuilder get _$this {
    final $v = _$v;
    if ($v != null) {
      _memberId = $v.memberId;
      _slices = $v.slices;
      _$v = null;
    }
    return this;
  }

  @override
  void replace(AssigneeSlicesView other) {
    _$v = other as _$AssigneeSlicesView;
  }

  @override
  void update(void Function(AssigneeSlicesViewBuilder)? updates) {
    if (updates != null) updates(this);
  }

  @override
  AssigneeSlicesView build() => _build();

  _$AssigneeSlicesView _build() {
    final _$result = _$v ??
        _$AssigneeSlicesView._(
          memberId: BuiltValueNullFieldError.checkNotNull(
              memberId, r'AssigneeSlicesView', 'memberId'),
          slices: BuiltValueNullFieldError.checkNotNull(
              slices, r'AssigneeSlicesView', 'slices'),
        );
    replace(_$result);
    return _$result;
  }
}

// ignore_for_file: deprecated_member_use_from_same_package,type=lint
