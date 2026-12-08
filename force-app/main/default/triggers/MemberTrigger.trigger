trigger MemberTrigger on Member__c (after update) {
    Set<Id> changedMemberIds = new Set<Id>();

    for (Integer i = 0; i < Trigger.new.size(); i++) {
        Member__c newMember = Trigger.new[i];
        Member__c oldMember = Trigger.old[i];

        if (newMember.User__c != oldMember.User__c) {
            changedMemberIds.add(newMember.Id);
        }
    }

    MembershipSharingService.syncGroupsForMembers(changedMemberIds);
}
