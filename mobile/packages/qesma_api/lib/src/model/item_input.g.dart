// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'item_input.dart';

// **************************************************************************
// BuiltValueGenerator
// **************************************************************************

class _$ItemInput extends ItemInput {
  @override
  final int? amountMinor;
  @override
  final BuiltList<String> assigneeMemberIds;
  @override
  final BuiltList<AssigneeSlicesInput>? assigneeSlices;
  @override
  final String name;
  @override
  final int? quantity;
  @override
  final int? slicesPerUnit;
  @override
  final int? unitAmountMinor;

  factory _$ItemInput([void Function(ItemInputBuilder)? updates]) =>
      (ItemInputBuilder()..update(updates))._build();

  _$ItemInput._(
      {this.amountMinor,
      required this.assigneeMemberIds,
      this.assigneeSlices,
      required this.name,
      this.quantity,
      this.slicesPerUnit,
      this.unitAmountMinor})
      : super._();
  @override
  ItemInput rebuild(void Function(ItemInputBuilder) updates) =>
      (toBuilder()..update(updates)).build();

  @override
  ItemInputBuilder toBuilder() => ItemInputBuilder()..replace(this);

  @override
  bool operator ==(Object other) {
    if (identical(other, this)) return true;
    return other is ItemInput &&
        amountMinor == other.amountMinor &&
        assigneeMemberIds == other.assigneeMemberIds &&
        assigneeSlices == other.assigneeSlices &&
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
    _$hash = $jc(_$hash, name.hashCode);
    _$hash = $jc(_$hash, quantity.hashCode);
    _$hash = $jc(_$hash, slicesPerUnit.hashCode);
    _$hash = $jc(_$hash, unitAmountMinor.hashCode);
    _$hash = $jf(_$hash);
    return _$hash;
  }

  @override
  String toString() {
    return (newBuiltValueToStringHelper(r'ItemInput')
          ..add('amountMinor', amountMinor)
          ..add('assigneeMemberIds', assigneeMemberIds)
          ..add('assigneeSlices', assigneeSlices)
          ..add('name', name)
          ..add('quantity', quantity)
          ..add('slicesPerUnit', slicesPerUnit)
          ..add('unitAmountMinor', unitAmountMinor))
        .toString();
  }
}

class ItemInputBuilder implements Builder<ItemInput, ItemInputBuilder> {
  _$ItemInput? _$v;

  int? _amountMinor;
  int? get amountMinor => _$this._amountMinor;
  set amountMinor(int? amountMinor) => _$this._amountMinor = amountMinor;

  ListBuilder<String>? _assigneeMemberIds;
  ListBuilder<String> get assigneeMemberIds =>
      _$this._assigneeMemberIds ??= ListBuilder<String>();
  set assigneeMemberIds(ListBuilder<String>? assigneeMemberIds) =>
      _$this._assigneeMemberIds = assigneeMemberIds;

  ListBuilder<AssigneeSlicesInput>? _assigneeSlices;
  ListBuilder<AssigneeSlicesInput> get assigneeSlices =>
      _$this._assigneeSlices ??= ListBuilder<AssigneeSlicesInput>();
  set assigneeSlices(ListBuilder<AssigneeSlicesInput>? assigneeSlices) =>
      _$this._assigneeSlices = assigneeSlices;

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

  ItemInputBuilder() {
    ItemInput._defaults(this);
  }

  ItemInputBuilder get _$this {
    final $v = _$v;
    if ($v != null) {
      _amountMinor = $v.amountMinor;
      _assigneeMemberIds = $v.assigneeMemberIds.toBuilder();
      _assigneeSlices = $v.assigneeSlices?.toBuilder();
      _name = $v.name;
      _quantity = $v.quantity;
      _slicesPerUnit = $v.slicesPerUnit;
      _unitAmountMinor = $v.unitAmountMinor;
      _$v = null;
    }
    return this;
  }

  @override
  void replace(ItemInput other) {
    _$v = other as _$ItemInput;
  }

  @override
  void update(void Function(ItemInputBuilder)? updates) {
    if (updates != null) updates(this);
  }

  @override
  ItemInput build() => _build();

  _$ItemInput _build() {
    _$ItemInput _$result;
    try {
      _$result = _$v ??
          _$ItemInput._(
            amountMinor: amountMinor,
            assigneeMemberIds: assigneeMemberIds.build(),
            assigneeSlices: _assigneeSlices?.build(),
            name: BuiltValueNullFieldError.checkNotNull(
                name, r'ItemInput', 'name'),
            quantity: quantity,
            slicesPerUnit: slicesPerUnit,
            unitAmountMinor: unitAmountMinor,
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
            r'ItemInput', _$failedField, e.toString());
      }
      rethrow;
    }
    replace(_$result);
    return _$result;
  }
}

// ignore_for_file: deprecated_member_use_from_same_package,type=lint
