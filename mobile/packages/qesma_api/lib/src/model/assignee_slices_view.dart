//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:built_value/built_value.dart';
import 'package:built_value/serializer.dart';

part 'assignee_slices_view.g.dart';

/// AssigneeSlicesView
///
/// Properties:
/// * [memberId] 
/// * [slices] 
@BuiltValue()
abstract class AssigneeSlicesView implements Built<AssigneeSlicesView, AssigneeSlicesViewBuilder> {
  @BuiltValueField(wireName: r'memberId')
  String get memberId;

  @BuiltValueField(wireName: r'slices')
  int get slices;

  AssigneeSlicesView._();

  factory AssigneeSlicesView([void updates(AssigneeSlicesViewBuilder b)]) = _$AssigneeSlicesView;

  @BuiltValueHook(initializeBuilder: true)
  static void _defaults(AssigneeSlicesViewBuilder b) => b;

  @BuiltValueSerializer(custom: true)
  static Serializer<AssigneeSlicesView> get serializer => _$AssigneeSlicesViewSerializer();
}

class _$AssigneeSlicesViewSerializer implements PrimitiveSerializer<AssigneeSlicesView> {
  @override
  final Iterable<Type> types = const [AssigneeSlicesView, _$AssigneeSlicesView];

  @override
  final String wireName = r'AssigneeSlicesView';

  Iterable<Object?> _serializeProperties(
    Serializers serializers,
    AssigneeSlicesView object, {
    FullType specifiedType = FullType.unspecified,
  }) sync* {
    yield r'memberId';
    yield serializers.serialize(
      object.memberId,
      specifiedType: const FullType(String),
    );
    yield r'slices';
    yield serializers.serialize(
      object.slices,
      specifiedType: const FullType(int),
    );
  }

  @override
  Object serialize(
    Serializers serializers,
    AssigneeSlicesView object, {
    FullType specifiedType = FullType.unspecified,
  }) {
    return _serializeProperties(serializers, object, specifiedType: specifiedType).toList();
  }

  void _deserializeProperties(
    Serializers serializers,
    Object serialized, {
    FullType specifiedType = FullType.unspecified,
    required List<Object?> serializedList,
    required AssigneeSlicesViewBuilder result,
    required List<Object?> unhandled,
  }) {
    for (var i = 0; i < serializedList.length; i += 2) {
      final key = serializedList[i] as String;
      final value = serializedList[i + 1];
      switch (key) {
        case r'memberId':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(String),
          ) as String;
          result.memberId = valueDes;
          break;
        case r'slices':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(int),
          ) as int;
          result.slices = valueDes;
          break;
        default:
          unhandled.add(key);
          unhandled.add(value);
          break;
      }
    }
  }

  @override
  AssigneeSlicesView deserialize(
    Serializers serializers,
    Object serialized, {
    FullType specifiedType = FullType.unspecified,
  }) {
    final result = AssigneeSlicesViewBuilder();
    final serializedList = (serialized as Iterable<Object?>).toList();
    final unhandled = <Object?>[];
    _deserializeProperties(
      serializers,
      serialized,
      specifiedType: specifiedType,
      serializedList: serializedList,
      unhandled: unhandled,
      result: result,
    );
    return result.build();
  }
}

