trigger SavingsGroupTermsTrigger on Savings_Group__c (before update) {
    Set<Id> changedGroups = new Set<Id>();

    for (Savings_Group__c current : Trigger.new) {
        Savings_Group__c prior = Trigger.oldMap.get(current.Id);
        if (current.Group_Type__c != prior.Group_Type__c
            || current.Frequency__c != prior.Frequency__c
            || current.Contribution_Amount__c != prior.Contribution_Amount__c
            || current.Status__c != prior.Status__c
            || current.Admin__c != prior.Admin__c) {
            changedGroups.add(current.Id);
        }
    }

    if (changedGroups.isEmpty()) {
        return;
    }

    Set<Id> activeGroups = new Set<Id>();
    for (Savings_Cycle__c cycle : [
        SELECT Savings_Group__c
        FROM Savings_Cycle__c
        WHERE Savings_Group__c IN :changedGroups
        AND Status__c = 'Active'
    ]) {
        activeGroups.add(cycle.Savings_Group__c);
    }

    for (Savings_Group__c current : Trigger.new) {
        if (!activeGroups.contains(current.Id)) {
            continue;
        }

        Savings_Group__c prior = Trigger.oldMap.get(current.Id);
        if (current.Group_Type__c != prior.Group_Type__c
            || current.Frequency__c != prior.Frequency__c
            || current.Contribution_Amount__c != prior.Contribution_Amount__c
            || current.Status__c != prior.Status__c
            || current.Admin__c != prior.Admin__c) {
            current.addError(
                'Group operational and contribution settings cannot change while a savings cycle is Active.'
            );
        }
    }
}
