trigger SavingsCycleTrigger on Savings_Cycle__c (before update, after update) {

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
