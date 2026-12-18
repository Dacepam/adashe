trigger MembershipAuditTrigger on Membership_Activation_Audit__c (before update, before delete) {
    if (Trigger.isUpdate) MembershipAuditHandler.rejectChanges(Trigger.new);
    if (Trigger.isDelete) MembershipAuditHandler.rejectChanges(Trigger.old);
}
