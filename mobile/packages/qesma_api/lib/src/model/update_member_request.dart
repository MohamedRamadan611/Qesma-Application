//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:built_value/built_value.dart';
import 'package:built_value/serializer.dart';

part 'update_member_request.g.dart';

/// UpdateMemberRequest
///
/// Properties:
/// * [avatarKey] 
/// * [clearAvatarKey] 
/// * [clearDefaultShareUnits] 
/// * [defaultShareUnits] 
/// * [displayName] 
/// * [role] 
/// * [status] 
@BuiltValue()
abstract class UpdateMemberRequest implements Built<UpdateMemberRequest, UpdateMemberRequestBuilder> {
  @BuiltValueField(wireName: r'avatarKey')
  String? get avatarKey;

  @BuiltValueField(wireName: r'clearAvatarKey')
  bool? get clearAvatarKey;

  @BuiltValueField(wireName: r'clearDefaultShareUnits')
  bool? get clearDefaultShareUnits;

  @BuiltValueField(wireName: r'defaultShareUnits')
  int? get defaultShareUnits;

  @BuiltValueField(wireName: r'displayName')
  String? get displayName;

  @BuiltValueField(wireName: r'role')
  String? get role;

  @BuiltValueField(wireName: r'status')
  String? get status;

  UpdateMemberRequest._();

  factory UpdateMemberRequest([void updates(UpdateMemberRequestBuilder b)]) = _$UpdateMemberRequest;

  @BuiltValueHook(initializeBuilder: true)
  static void _defaults(UpdateMemberRequestBuilder b) => b;

  @BuiltValueSerializer(custom: true)
  static Serializer<UpdateMemberRequest> get serializer => _$UpdateMemberRequestSerializer();
}

class _$UpdateMemberRequestSerializer implements PrimitiveSerializer<UpdateMemberRequest> {
  @override
  final Iterable<Type> types = const [UpdateMemberRequest, _$UpdateMemberRequest];

  @override
  final String wireName = r'UpdateMemberRequest';

  Iterable<Object?> _serializeProperties(
    Serializers serializers,
    UpdateMemberRequest object, {
    FullType specifiedType = FullType.unspecified,
  }) sync* {
    if (object.avatarKey != null) {
      yield r'avatarKey';
      yield serializers.serialize(
        object.avatarKey,
        specifiedType: const FullType(String),
      );
    }
    if (object.clearAvatarKey != null) {
      yield r'clearAvatarKey';
      yield serializers.serialize(
        object.clearAvatarKey,
        specifiedType: const FullType(bool),
      );
    }
    if (object.clearDefaultShareUnits != null) {
      yield r'clearDefaultShareUnits';
      yield serializers.serialize(
        object.clearDefaultShareUnits,
        specifiedType: const FullType(bool),
      );
    }
    if (object.defaultShareUnits != null) {
      yield r'defaultShareUnits';
      yield serializers.serialize(
        object.defaultShareUnits,
        specifiedType: const FullType(int),
      );
    }
    if (object.displayName != null) {
      yield r'displayName';
      yield serializers.serialize(
        object.displayName,
        specifiedType: const FullType(String),
      );
    }
    if (object.role != null) {
      yield r'role';
      yield serializers.serialize(
        object.role,
        specifiedType: const FullType(String),
      );
    }
    if (object.status != null) {
      yield r'status';
      yield serializers.serialize(
        object.status,
        specifiedType: const FullType(String),
      );
    }
  }

  @override
  Object serialize(
    Serializers serializers,
    UpdateMemberRequest object, {
    FullType specifiedType = FullType.unspecified,
  }) {
    return _serializeProperties(serializers, object, specifiedType: specifiedType).toList();
  }

  void _deserializeProperties(
    Serializers serializers,
    Object serialized, {
    FullType specifiedType = FullType.unspecified,
    required List<Object?> serializedList,
    required UpdateMemberRequestBuilder result,
    required List<Object?> unhandled,
  }) {
    for (var i = 0; i < serializedList.length; i += 2) {
      final key = serializedList[i] as String;
      final value = serializedList[i + 1];
      switch (key) {
        case r'avatarKey':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(String),
          ) as String;
          result.avatarKey = valueDes;
          break;
        case r'clearAvatarKey':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(bool),
          ) as bool;
          result.clearAvatarKey = valueDes;
          break;
        case r'clearDefaultShareUnits':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(bool),
          ) as bool;
          result.clearDefaultShareUnits = valueDes;
          break;
        case r'defaultShareUnits':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(int),
          ) as int;
          result.defaultShareUnits = valueDes;
          break;
        case r'displayName':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(String),
          ) as String;
          result.displayName = valueDes;
          break;
        case r'role':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(String),
          ) as String;
          result.role = valueDes;
          break;
        case r'status':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(String),
          ) as String;
          result.status = valueDes;
          break;
        default:
          unhandled.add(key);
          unhandled.add(value);
          break;
      }
    }
  }

  @override
  UpdateMemberRequest deserialize(
    Serializers serializers,
    Object serialized, {
    FullType specifiedType = FullType.unspecified,
  }) {
    final result = UpdateMemberRequestBuilder();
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

