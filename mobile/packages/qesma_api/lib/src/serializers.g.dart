// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'serializers.dart';

// **************************************************************************
// BuiltValueGenerator
// **************************************************************************

Serializers _$serializers = (Serializers().toBuilder()
      ..add($Problem.serializer)
      ..add(ActivityItem.serializer)
      ..add(ActivityItemTypeEnum.serializer)
      ..add(ActivityPage.serializer)
      ..add(AssigneeSlicesInput.serializer)
      ..add(AssigneeSlicesView.serializer)
      ..add(AuthResponse.serializer)
      ..add(BalanceView.serializer)
      ..add(ChangePasswordRequest.serializer)
      ..add(Charges.serializer)
      ..add(CreateGroupRequest.serializer)
      ..add(CreateMemberRequest.serializer)
      ..add(DeleteAccountRequest.serializer)
      ..add(DiscountCharge.serializer)
      ..add(DiscountInput.serializer)
      ..add(EventPayload.serializer)
      ..add(EventPayloadPreviousRoleEnum.serializer)
      ..add(EventPayloadRoleEnum.serializer)
      ..add(ExpenseCommand.serializer)
      ..add(ExpensePreview.serializer)
      ..add(ExpenseRevisionView.serializer)
      ..add(ExpenseView.serializer)
      ..add(ForgotPasswordRequest.serializer)
      ..add(GoogleLoginRequest.serializer)
      ..add(GroupDto.serializer)
      ..add(GroupNotificationPrefsView.serializer)
      ..add(GroupSummaryDto.serializer)
      ..add(InviteCommand.serializer)
      ..add(InvitePreview.serializer)
      ..add(InviteView.serializer)
      ..add(ItemInput.serializer)
      ..add(ItemView.serializer)
      ..add(JoinCommand.serializer)
      ..add(JoinRequestView.serializer)
      ..add(JoinView.serializer)
      ..add(JoinedMember.serializer)
      ..add(LoginRequest.serializer)
      ..add(MarkReadRequest.serializer)
      ..add(MarkReadResult.serializer)
      ..add(MemberDto.serializer)
      ..add(Net.serializer)
      ..add(NotificationItem.serializer)
      ..add(NotificationItemTypeEnum.serializer)
      ..add(NotificationPage.serializer)
      ..add(NotificationPrefsView.serializer)
      ..add(PageResponseExpenseView.serializer)
      ..add(PageResponseGroupSummaryDto.serializer)
      ..add(PageResponseInviteView.serializer)
      ..add(PageResponseJoinRequestView.serializer)
      ..add(PageResponseSettlementView.serializer)
      ..add(PayerInput.serializer)
      ..add(PayerView.serializer)
      ..add(PaymentHandlesView.serializer)
      ..add(ProblemCodeEnum.serializer)
      ..add(ProblemGroupsInner.serializer)
      ..add(RefreshRequest.serializer)
      ..add(RegisterRequest.serializer)
      ..add(RemindCommand.serializer)
      ..add(ReminderView.serializer)
      ..add(ResetPasswordRequest.serializer)
      ..add(ServiceCharge.serializer)
      ..add(ServiceInput.serializer)
      ..add(SettlementCommand.serializer)
      ..add(SettlementView.serializer)
      ..add(ShareInput.serializer)
      ..add(ShareParticipantInput.serializer)
      ..add(ShareView.serializer)
      ..add(TaxCharge.serializer)
      ..add(TaxInput.serializer)
      ..add(TokenResponse.serializer)
      ..add(TransferOwnershipRequest.serializer)
      ..add(TransferView.serializer)
      ..add(Unclaimed.serializer)
      ..add(UnreadCount.serializer)
      ..add(UpdateGroupNotificationPrefsRequest.serializer)
      ..add(UpdateGroupRequest.serializer)
      ..add(UpdateMeRequest.serializer)
      ..add(UpdateMemberRequest.serializer)
      ..add(UpdateNotificationPrefsRequest.serializer)
      ..add(UpdatePaymentHandlesRequest.serializer)
      ..add(UserDto.serializer)
      ..add(VerifyEmailRequest.serializer)
      ..add(VersionConflictProblem.serializer)
      ..addBuilderFactory(
          const FullType(BuiltList, const [const FullType(ActivityItem)]),
          () => ListBuilder<ActivityItem>())
      ..addBuilderFactory(
          const FullType(BuiltList, const [const FullType(ExpenseView)]),
          () => ListBuilder<ExpenseView>())
      ..addBuilderFactory(
          const FullType(BuiltList, const [const FullType(GroupSummaryDto)]),
          () => ListBuilder<GroupSummaryDto>())
      ..addBuilderFactory(
          const FullType(BuiltList, const [const FullType(InviteView)]),
          () => ListBuilder<InviteView>())
      ..addBuilderFactory(
          const FullType(BuiltList, const [const FullType(ItemInput)]),
          () => ListBuilder<ItemInput>())
      ..addBuilderFactory(
          const FullType(BuiltList, const [const FullType(String)]),
          () => ListBuilder<String>())
      ..addBuilderFactory(
          const FullType(BuiltList, const [const FullType(PayerInput)]),
          () => ListBuilder<PayerInput>())
      ..addBuilderFactory(
          const FullType(
              BuiltList, const [const FullType(ShareParticipantInput)]),
          () => ListBuilder<ShareParticipantInput>())
      ..addBuilderFactory(
          const FullType(BuiltList, const [const FullType(ShareInput)]),
          () => ListBuilder<ShareInput>())
      ..addBuilderFactory(
          const FullType(BuiltList, const [const FullType(ItemView)]),
          () => ListBuilder<ItemView>())
      ..addBuilderFactory(
          const FullType(BuiltList, const [const FullType(PayerView)]),
          () => ListBuilder<PayerView>())
      ..addBuilderFactory(
          const FullType(BuiltList, const [const FullType(ShareView)]),
          () => ListBuilder<ShareView>())
      ..addBuilderFactory(
          const FullType(BuiltList, const [const FullType(JoinRequestView)]),
          () => ListBuilder<JoinRequestView>())
      ..addBuilderFactory(
          const FullType(BuiltList, const [const FullType(MemberDto)]),
          () => ListBuilder<MemberDto>())
      ..addBuilderFactory(
          const FullType(BuiltList, const [const FullType(Net)]),
          () => ListBuilder<Net>())
      ..addBuilderFactory(
          const FullType(BuiltList, const [const FullType(TransferView)]),
          () => ListBuilder<TransferView>())
      ..addBuilderFactory(
          const FullType(BuiltList, const [const FullType(NotificationItem)]),
          () => ListBuilder<NotificationItem>())
      ..addBuilderFactory(
          const FullType(BuiltList, const [const FullType(ProblemGroupsInner)]),
          () => ListBuilder<ProblemGroupsInner>())
      ..addBuilderFactory(
          const FullType(BuiltList, const [const FullType(ProblemGroupsInner)]),
          () => ListBuilder<ProblemGroupsInner>())
      ..addBuilderFactory(
          const FullType(BuiltList, const [const FullType(SettlementView)]),
          () => ListBuilder<SettlementView>())
      ..addBuilderFactory(
          const FullType(BuiltList, const [const FullType(ShareView)]),
          () => ListBuilder<ShareView>())
      ..addBuilderFactory(
          const FullType(BuiltList, const [const FullType(String)]),
          () => ListBuilder<String>())
      ..addBuilderFactory(
          const FullType(BuiltList, const [const FullType(String)]),
          () => ListBuilder<String>())
      ..addBuilderFactory(
          const FullType(BuiltList, const [const FullType(String)]),
          () => ListBuilder<String>())
      ..addBuilderFactory(
          const FullType(
              BuiltList, const [const FullType(AssigneeSlicesInput)]),
          () => ListBuilder<AssigneeSlicesInput>())
      ..addBuilderFactory(
          const FullType(BuiltList, const [const FullType(String)]),
          () => ListBuilder<String>())
      ..addBuilderFactory(
          const FullType(BuiltList, const [const FullType(AssigneeSlicesView)]),
          () => ListBuilder<AssigneeSlicesView>())
      ..addBuilderFactory(
          const FullType(BuiltList, const [const FullType(Unclaimed)]),
          () => ListBuilder<Unclaimed>()))
    .build();

// ignore_for_file: deprecated_member_use_from_same_package,type=lint
