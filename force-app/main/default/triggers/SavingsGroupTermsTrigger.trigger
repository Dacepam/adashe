trigger SavingsGroupTermsTrigger on Savings_Group__c (before update) {
    Set<Id> changedGroups = new Set<Id>();
    for (Savings_Group__c current : Trigger.new) {
        Savings_Group__c prior = Trigger.oldMap.get(current.Id);
        if (current.Group_Type__c != prior.Group_Type__c
            || current.Frequency__c != prior.Frequency__c
            || current.Contribution_Amount__c != prior.Contribution_Amount__c
            || current.Status__c != prior.Status__c) {
            changedGroups.add(current.Id);
        }
    }
    if (!changedGroups.isEmpty()) {
        Set<Id> activeGroups = new Set<Id>();
        for (Savings_Cycle__c cycle : [SELECT Savings_Group__c FROM Savings_Cycle__c
            WHERE Savings_Group__c IN :changedGroups AND Status__c = 'Active']) {
            activeGroups.add(cycle.Savings_Group__c);
        }
        for (Savings_Group__c current : Trigger.new) {
            if (activeGroups.contains(current.Id)) {
                Savings_Group__c prior = Trigger.oldMap.get(current.Id);
                if (current.Group_Type__c != prior.Group_Type__c
                    || current.Frequency__c != prior.Frequency__c
                    || current.Contribution_Amount__c != prior.Contribution_Amount__c
                    || current.Status__c != prior.Status__c) {
                    current.addError('Group settings cannot change while a savings cycle is Active.');
                }
            }
        }
    }
}
