trigger MemberTrigger on Member__c (before insert, before update, after insert, after update, after undelete) {
    if (Trigger.isBefore) {
        MemberUserLinkGuard.validateUniqueUserLinks(Trigger.new);
    }
    if (Trigger.isUndelete) {
        MemberUserLinkGuard.validateUniqueUserLinks(Trigger.new);
    }
    Set<Id> memberIds = new Set<Id>();
    if (Trigger.isInsert || Trigger.isUndelete) {
        for (Member__c m : Trigger.new) memberIds.add(m.Id);
    }
    if (Trigger.isUpdate) {
        for (Integer i = 0; i < Trigger.new.size(); i++) {
            if (Trigger.new[i].User__c != Trigger.old[i].User__c) {
                memberIds.add(Trigger.new[i].Id);
            }
        }
    }
    if (!memberIds.isEmpty()) {
        MembershipSharingService.syncGroupsForMembers(memberIds);
    }
}
