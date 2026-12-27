// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'item_view.dart';

// **************************************************************************
// BuiltValueGenerator
// **************************************************************************

class _$ItemView extends ItemView {
  @override
  final int amountMinor;
  @override
  final BuiltList<String> assigneeMemberIds;
  @override
  final BuiltList<AssigneeSlicesView>? assigneeSlices;
  @override
  final String id;
  @override
  final String name;
  @override
  final int quantity;
  @override
  final int? slicesPerUnit;
  @override
  final int unitAmountMinor;

  factory _$ItemView([void Function(ItemViewBuilder)? updates]) =>
      (ItemViewBuilder()..update(updates))._build();

  _$ItemView._(
      {required this.amountMinor,
      required this.assigneeMemberIds,
      this.assigneeSlices,
      required this.id,
      required this.name,
      required this.quantity,
      this.slicesPerUnit,
      required this.unitAmountMinor})
      : super._();
  @override
  ItemView rebuild(void Function(ItemViewBuilder) updates) =>
      (toBuilder()..update(updates)).build();

  @override
  ItemViewBuilder toBuilder() => ItemViewBuilder()..replace(this);

  @override
  bool operator ==(Object other) {
    if (identical(other, this)) return true;
    return other is ItemView &&
        amountMinor == other.amountMinor &&
        assigneeMemberIds == other.assigneeMemberIds &&
        assigneeSlices == other.assigneeSlices &&
        id == other.id &&
        name == other.name &&
        quantity == other.quantity &&
        slicesPerUnit == other.slicesPerUnit &&
        unitAmountMinor == other.unitAmountMinor;
  }

  @override
  int get hashCode {
    var _$hash = 0;
    _$hash = $jc(_$hash, amountMinor.hashCode);
    _$hash = $jc(_$hash, assigneeMemberIds.hashCode);
    _$hash = $jc(_$hash, assigneeSlices.hashCode);
    _$hash = $jc(_$hash, id.hashCode);
    _$hash = $jc(_$hash, name.hashCode);
    _$hash = $jc(_$hash, quantity.hashCode);
    _$hash = $jc(_$hash, slicesPerUnit.hashCode);
    _$hash = $jc(_$hash, unitAmountMinor.hashCode);
    _$hash = $jf(_$hash);
    return _$hash;
  }

  @override
  String toString() {
    return (newBuiltValueToStringHelper(r'ItemView')
          ..add('amountMinor', amountMinor)
          ..add('assigneeMemberIds', assigneeMemberIds)
          ..add('assigneeSlices', assigneeSlices)
          ..add('id', id)
          ..add('name', name)
          ..add('quantity', quantity)
          ..add('slicesPerUnit', slicesPerUnit)
          ..add('unitAmountMinor', unitAmountMinor))
        .toString();
  }
}

class ItemViewBuilder implements Builder<ItemView, ItemViewBuilder> {
  _$ItemView? _$v;

  int? _amountMinor;
  int? get amountMinor => _$this._amountMinor;
  set amountMinor(int? amountMinor) => _$this._amountMinor = amountMinor;

  ListBuilder<String>? _assigneeMemberIds;
  ListBuilder<String> get assigneeMemberIds =>
      _$this._assigneeMemberIds ??= ListBuilder<String>();
  set assigneeMemberIds(ListBuilder<String>? assigneeMemberIds) =>
      _$this._assigneeMemberIds = assigneeMemberIds;

  ListBuilder<AssigneeSlicesView>? _assigneeSlices;
  ListBuilder<AssigneeSlicesView> get assigneeSlices =>
      _$this._assigneeSlices ??= ListBuilder<AssigneeSlicesView>();
  set assigneeSlices(ListBuilder<AssigneeSlicesView>? assigneeSlices) =>
      _$this._assigneeSlices = assigneeSlices;

  String? _id;
  String? get id => _$this._id;
  set id(String? id) => _$this._id = id;

  String? _name;
  String? get name => _$this._name;
  set name(String? name) => _$this._name = name;

  int? _quantity;
  int? get quantity => _$this._quantity;
  set quantity(int? quantity) => _$this._quantity = quantity;

  int? _slicesPerUnit;
  int? get slicesPerUnit => _$this._slicesPerUnit;
  set slicesPerUnit(int? slicesPerUnit) =>
      _$this._slicesPerUnit = slicesPerUnit;

  int? _unitAmountMinor;
  int? get unitAmountMinor => _$this._unitAmountMinor;
  set unitAmountMinor(int? unitAmountMinor) =>
      _$this._unitAmountMinor = unitAmountMinor;

  ItemViewBuilder() {
    ItemView._defaults(this);
  }

  ItemViewBuilder get _$this {
    final $v = _$v;
    if ($v != null) {
      _amountMinor = $v.amountMinor;
      _assigneeMemberIds = $v.assigneeMemberIds.toBuilder();
      _assigneeSlices = $v.assigneeSlices?.toBuilder();
      _id = $v.id;
      _name = $v.name;
      _quantity = $v.quantity;
      _slicesPerUnit = $v.slicesPerUnit;
      _unitAmountMinor = $v.unitAmountMinor;
      _$v = null;
    }
    return this;
  }

  @override
  void replace(ItemView other) {
    _$v = other as _$ItemView;
  }

  @override
  void update(void Function(ItemViewBuilder)? updates) {
    if (updates != null) updates(this);
  }

  @override
  ItemView build() => _build();

  _$ItemView _build() {
    _$ItemView _$result;
    try {
      _$result = _$v ??
          _$ItemView._(
            amountMinor: BuiltValueNullFieldError.checkNotNull(
                amountMinor, r'ItemView', 'amountMinor'),
            assigneeMemberIds: assigneeMemberIds.build(),
            assigneeSlices: _assigneeSlices?.build(),
            id: BuiltValueNullFieldError.checkNotNull(id, r'ItemView', 'id'),
            name: BuiltValueNullFieldError.checkNotNull(
                name, r'ItemView', 'name'),
            quantity: BuiltValueNullFieldError.checkNotNull(
                quantity, r'ItemView', 'quantity'),
            slicesPerUnit: slicesPerUnit,
            unitAmountMinor: BuiltValueNullFieldError.checkNotNull(
                unitAmountMinor, r'ItemView', 'unitAmountMinor'),
          );
    } catch (_) {
      late String _$failedField;
      try {
        _$failedField = 'assigneeMemberIds';
        assigneeMemberIds.build();
        _$failedField = 'assigneeSlices';
        _assigneeSlices?.build();
      } catch (e) {
        throw BuiltValueNestedFieldError(
            r'ItemView', _$failedField, e.toString());
      }
      rethrow;
    }
    replace(_$result);
    return _$result;
  }
}

// ignore_for_file: deprecated_member_use_from_same_package,type=lint
