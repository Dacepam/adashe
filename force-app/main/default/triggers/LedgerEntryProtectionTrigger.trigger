trigger LedgerEntryProtectionTrigger on Ledger_Entry__c (
    before update,
    before delete
) {
    if (Trigger.isUpdate) {
        for (Ledger_Entry__c entry : Trigger.new) {
            entry.addError(
                'Ledger entries are immutable. Post a reversal instead.'
            );
        }
    }

    if (Trigger.isDelete) {
        for (Ledger_Entry__c entry : Trigger.old) {
            entry.addError(
                'Ledger entries cannot be deleted. Post a reversal instead.'
            );
        }
    }
}
