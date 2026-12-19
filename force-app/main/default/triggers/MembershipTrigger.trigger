trigger MembershipTrigger on Membership__c (
    before insert,
    before update,
    after insert,
    after update,
    after delete,
    after undelete
) {
    if (Trigger.isBefore) {
        MembershipActivationHandler.stampActivation(Trigger.new,
            Trigger.isUpdate ? Trigger.oldMap : null);
    }
    if (Trigger.isAfter && (Trigger.isInsert || Trigger.isUpdate)) {
        MembershipActivationHandler.scheduleActivated(Trigger.new,
            Trigger.isUpdate ? Trigger.oldMap : null);
    }
    Set<Id> affectedGroupIds = new Set<Id>();
    Set<Id> affectedMemberIds = new Set<Id>();

    if (Trigger.isInsert || Trigger.isUndelete) {
        for (Membership__c membership : Trigger.new) {
            affectedGroupIds.add(membership.Savings_Group__c);
            affectedMemberIds.add(membership.Member__c);
        }
    }

    if (Trigger.isUpdate) {
        for (Integer i = 0; i < Trigger.new.size(); i++) {
            Membership__c newMembership = Trigger.new[i];
            Membership__c oldMembership = Trigger.old[i];

            if (newMembership.Status__c != oldMembership.Status__c
                || newMembership.Member__c != oldMembership.Member__c
                || newMembership.Savings_Group__c != oldMembership.Savings_Group__c) {

                affectedGroupIds.add(newMembership.Savings_Group__c);
                affectedGroupIds.add(oldMembership.Savings_Group__c);
                affectedMemberIds.add(newMembership.Member__c);
                affectedMemberIds.add(oldMembership.Member__c);
            }
        }
    }

    if (Trigger.isDelete) {
        for (Membership__c membership : Trigger.old) {
            affectedGroupIds.add(membership.Savings_Group__c);
            affectedMemberIds.add(membership.Member__c);
        }
    }

    affectedGroupIds.remove(null);

    MembershipSharingService.syncGroups(affectedGroupIds);
    affectedMemberIds.remove(null);
    MembershipSharingService.syncChairmanMemberSharesForMembers(affectedMemberIds);
}
