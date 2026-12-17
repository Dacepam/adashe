trigger GroupOnboardingAuditProtectionTrigger on Group_Onboarding_Audit__c (
    before update,
    before delete
) {
    if (Trigger.isUpdate) {
        for (Group_Onboarding_Audit__c auditRecord : Trigger.new) {
            auditRecord.addError(
                'Group onboarding audit records are immutable and cannot be edited.'
            );
        }
    }

    if (Trigger.isDelete) {
        for (Group_Onboarding_Audit__c auditRecord : Trigger.old) {
            auditRecord.addError(
                'Group onboarding audit records cannot be deleted.'
            );
        }
    }
}
