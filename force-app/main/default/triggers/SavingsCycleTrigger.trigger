trigger SavingsCycleTrigger on Savings_Cycle__c (before insert, before update, after update) {

    if (Trigger.isBefore && Trigger.isInsert) {
        List<Savings_Cycle__c> activeCycles = new List<Savings_Cycle__c>();
        for (Savings_Cycle__c cycle : Trigger.new) {
            if (cycle.Status__c == 'Active') {
                activeCycles.add(cycle);
            } else {
                cycle.Group_Type_Snapshot__c = null;
                cycle.Contribution_Frequency_Snapshot__c = null;
                cycle.Contribution_Amount_Snapshot__c = null;
            }
        }
        if (!activeCycles.isEmpty()) CycleTermsService.capture(activeCycles);
    }

    if (Trigger.isBefore && Trigger.isUpdate) {
        SavingsCycleTriggerHandler.beforeUpdate(
            Trigger.new,
            Trigger.oldMap
        );
    }

    if (Trigger.isAfter && Trigger.isUpdate) {
        SavingsCycleTriggerHandler.afterUpdate(
            Trigger.new,
            Trigger.oldMap
        );
    }
}
