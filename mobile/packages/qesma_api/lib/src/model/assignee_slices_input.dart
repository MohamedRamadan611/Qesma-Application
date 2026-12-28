//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:built_value/built_value.dart';
import 'package:built_value/serializer.dart';

part 'assignee_slices_input.g.dart';

/// AssigneeSlicesInput
///
/// Properties:
/// * [memberId] 
/// * [slices] 
@BuiltValue()
abstract class AssigneeSlicesInput implements Built<AssigneeSlicesInput, AssigneeSlicesInputBuilder> {
  @BuiltValueField(wireName: r'memberId')
  String get memberId;

  @BuiltValueField(wireName: r'slices')
  int get slices;

  AssigneeSlicesInput._();

  factory AssigneeSlicesInput([void updates(AssigneeSlicesInputBuilder b)]) = _$AssigneeSlicesInput;

  @BuiltValueHook(initializeBuilder: true)
  static void _defaults(AssigneeSlicesInputBuilder b) => b;

  @BuiltValueSerializer(custom: true)
  static Serializer<AssigneeSlicesInput> get serializer => _$AssigneeSlicesInputSerializer();
}

class _$AssigneeSlicesInputSerializer implements PrimitiveSerializer<AssigneeSlicesInput> {
  @override
  final Iterable<Type> types = const [AssigneeSlicesInput, _$AssigneeSlicesInput];

  @override
  final String wireName = r'AssigneeSlicesInput';

  Iterable<Object?> _serializeProperties(
    Serializers serializers,
    AssigneeSlicesInput object, {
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
    AssigneeSlicesInput object, {
    FullType specifiedType = FullType.unspecified,
  }) {
    return _serializeProperties(serializers, object, specifiedType: specifiedType).toList();
  }

  void _deserializeProperties(
    Serializers serializers,
    Object serialized, {
    FullType specifiedType = FullType.unspecified,
    required List<Object?> serializedList,
    required AssigneeSlicesInputBuilder result,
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
  AssigneeSlicesInput deserialize(
    Serializers serializers,
    Object serialized, {
    FullType specifiedType = FullType.unspecified,
  }) {
    final result = AssigneeSlicesInputBuilder();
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

