trigger CycleChangeLogProtectionTrigger on Cycle_Change_Log__c (
    before update,
    before delete
) {
    if (Trigger.isUpdate) {
        for (Cycle_Change_Log__c entry : Trigger.new) {
            entry.addError('Cycle Change Log records are read-only and cannot be edited.');
        }
    }

    if (Trigger.isDelete) {
        for (Cycle_Change_Log__c entry : Trigger.old) {
            entry.addError('Cycle Change Log records cannot be deleted.');
        }
    }
}
