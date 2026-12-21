trigger SavingsGroupSharingTrigger on Savings_Group__c
    (after insert, after update, after undelete) {
    Set<Id> groupIds = new Set<Id>();
    if (Trigger.isInsert || Trigger.isUndelete) {
        for (Savings_Group__c g : Trigger.new) groupIds.add(g.Id);
    }
    if (Trigger.isUpdate) {
        for (Integer i = 0; i < Trigger.new.size(); i++) {
            if (Trigger.new[i].Admin__c != Trigger.old[i].Admin__c
                || Trigger.new[i].Platform_Administrator__c
                    != Trigger.old[i].Platform_Administrator__c) {
                groupIds.add(Trigger.new[i].Id);
            }
        }
    }
    if (!groupIds.isEmpty()) MembershipSharingService.syncGroups(groupIds);
}