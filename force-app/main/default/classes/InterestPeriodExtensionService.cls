public with sharing class InterestPeriodExtensionService {

    @AuraEnabled
    public static void extendInterestPeriod(
        Id cycleId,
        Date newEndDate,
        String reason
    ) {
        if (cycleId == null) {
            throw new AuraHandledException('A Savings Cycle ID is required.');
        }

        if (newEndDate == null) {
            throw new AuraHandledException('A new interest period end date is required.');
        }

        if (String.isBlank(reason)) {
            throw new AuraHandledException('A reason for the extension is required.');
        }

        Savings_Cycle__c cycle = [
            SELECT Id, Status__c, End_Date__c, Interest_Period_End__c
            FROM Savings_Cycle__c
            WHERE Id = :cycleId
            LIMIT 1
            FOR UPDATE
        ];

        if (cycle.Status__c != 'Active') {
            throw new AuraHandledException(
                'Only Active cycles can have their interest period extended.'
            );
        }

        if (cycle.Interest_Period_End__c == null
            || newEndDate <= cycle.Interest_Period_End__c) {
            throw new AuraHandledException(
                'The new date must be later than the current interest period end date.'
            );
        }

        if (cycle.End_Date__c == null || newEndDate > cycle.End_Date__c) {
            throw new AuraHandledException(
                'The new interest period end date cannot be later than the savings end date.'
            );
        }

        cycle.Interest_Period_End__c = newEndDate;
        cycle.Change_Reason__c = reason.trim();

        update cycle;
    }
}
