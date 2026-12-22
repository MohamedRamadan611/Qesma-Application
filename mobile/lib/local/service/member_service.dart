import 'package:drift/drift.dart';
import 'package:qesma_api/qesma_api.dart';
import 'package:qesma_engine/qesma_engine.dart' show Limits;

import '../db/local_database.dart';
import '../errors.dart';
import 'field_rules.dart';
import 'local_context.dart';
import 'views.dart';

/// Members (spec 3.1, 8.2): add, rename and delete ghost members, a port of Java `MemberService` for one local user.
/// Role and status changes are server-only (STANDALONE_SPEC 4): a PATCH carrying them is 422.
final class MemberService {
  MemberService(this._ctx);

  final LocalContext _ctx;

  LocalDatabase get _db => _ctx.db;

  Future<MemberDto> add(String groupId, String? displayName, {String? avatarKey}) => _db.transaction(() async {
        final access = await _ctx.requireGroup(groupId);
        final name = FieldRules.name(displayName, FieldRules.memberNameMax, 'displayName');
        FieldRules.avatarKey(avatarKey);
        await _requireUniqueName(groupId, name, exceptMemberId: null);
        final sortOrder = await _db.groupsDao.nextMemberSeq(groupId); // never reused (A20)
        final id = _ctx.newId();
        await _db.membersDao.insertMember(
          id: id,
          groupId: groupId,
          displayName: name,
          sortOrder: sortOrder,
          createdAt: _ctx.clock(),
          avatarKey: avatarKey,
        );
        return memberDto((await _db.membersDao.findById(id))!, access.profile);
      });

  /// Renames a member and/or sets or clears its default SHARES weight (A188, A193) or avatar (A202); a port of Java
  /// `MemberService.update`.
  /// Every check runs before the first write, so a rejected field means nothing is applied.
  Future<MemberDto> update(String groupId, String memberId,
          {String? displayName,
          String? role,
          String? status,
          int? defaultShareUnits,
          bool clearDefaultShareUnits = false,
          String? avatarKey,
          bool clearAvatarKey = false}) =>
      _db.transaction(() async {
        final access = await _ctx.requireGroup(groupId);
        final member = access.member(memberId);
        if (member == null) throw LocalApiException.notFound();
        final touchesDefault = defaultShareUnits != null || clearDefaultShareUnits;
        final touchesAvatar = avatarKey != null || clearAvatarKey;
        if (displayName == null && role == null && status == null && !touchesDefault && !touchesAvatar) {
          throw LocalApiException.validation('Send at least one of displayName, role, status, defaultShareUnits, '
              'clearDefaultShareUnits, avatarKey or clearAvatarKey');
        }
        if (role != null || status != null) {
          throw LocalApiException.validation('Roles and member status cannot be changed in this app');
        }
        if (defaultShareUnits != null && clearDefaultShareUnits) {
          throw LocalApiException.validation('defaultShareUnits and clearDefaultShareUnits cannot both be sent');
        }
        if (defaultShareUnits != null &&
            (defaultShareUnits < Limits.minShareUnits || defaultShareUnits > Limits.maxShareUnits)) {
          throw LocalApiException.validation(
              'defaultShareUnits must be between ${Limits.minShareUnits} and ${Limits.maxShareUnits}');
        }
        FieldRules.avatarPatch(avatarKey, clearAvatarKey);
        if (touchesAvatar && member.userId != null) {
          throw LocalApiException.validation('A member with an account uses the avatar of their profile');
        }
        String? name;
        if (displayName != null) {
          name = FieldRules.name(displayName, FieldRules.memberNameMax, 'displayName');
          await _requireUniqueName(groupId, name, exceptMemberId: memberId);
        }
        if (name != null && name != member.displayName) await _db.membersDao.rename(memberId, name);
        if (touchesDefault) await _db.membersDao.setDefaultShareUnits(memberId, defaultShareUnits);
        if (touchesAvatar) await _db.membersDao.setAvatarKey(memberId, avatarKey); // null here means clearAvatarKey
        return memberDto((await _db.membersDao.findById(memberId))!, access.profile);
      });

  /// A member with an account (the owner, "you") is protected; a member used anywhere in the ledger (payer, share,
  /// item assignee even when owing 0, soft-deleted expenses included, or a settlement of any status) stays.
  Future<void> delete(String groupId, String memberId) => _db.transaction(() async {
        final access = await _ctx.requireGroup(groupId);
        final member = access.member(memberId);
        if (member == null) throw LocalApiException.notFound();
        if (member.userId != null) {
          throw LocalApiException.conflict('OWNER_MEMBER_PROTECTED', 'A member with an account cannot be removed');
        }
        final used = await _db.customSelect(
          'SELECT EXISTS(SELECT 1 FROM expense_payers WHERE member_id = ?1) '
          'OR EXISTS(SELECT 1 FROM expense_splits WHERE member_id = ?1) '
          'OR EXISTS(SELECT 1 FROM expense_item_assignees WHERE member_id = ?1) '
          'OR EXISTS(SELECT 1 FROM settlements WHERE from_member_id = ?1 OR to_member_id = ?1) AS used',
          variables: [Variable.withString(memberId)],
          readsFrom: {_db.expensePayers, _db.expenseSplits, _db.expenseItemAssignees, _db.settlements},
        ).getSingle();
        if (used.read<bool>('used')) {
          throw LocalApiException.conflict('MEMBER_HAS_TRANSACTIONS', 'This member is used by expenses or payments');
        }
        // SA10: the treasurer stays (Java's V20 foreign key refuses this delete; there is no dedicated code).
        if (access.group.treasurerMemberId == memberId) {
          throw LocalApiException.conflict('MEMBER_HAS_TRANSACTIONS', 'This member is the pool treasurer');
        }
        await _db.membersDao.deleteMember(memberId);
      });

  /// Names are unique per group on the normalized key (A152); the member being renamed may keep its own name.
  Future<void> _requireUniqueName(String groupId, String name, {required String? exceptMemberId}) async {
    final existing = await _db.membersDao.findByName(groupId, name);
    if (existing != null && existing.id != exceptMemberId) {
      throw LocalApiException.conflict('DUPLICATE_MEMBER_NAME', 'A member with this name already exists');
    }
  }
}
