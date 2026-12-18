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

        throw new AuraHandledException(
            'Interest period dates cannot change while the cycle is Active.'
        );
    }
}
