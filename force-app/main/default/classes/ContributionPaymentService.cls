public with sharing class ContributionPaymentService {
    public static void recordPayment(
        Id contributionId,
        Decimal amountPaid,
        Date paidDate
    ) {
        if (contributionId == null) {
            throw new AuraHandledException('A contribution ID is required.');
        }
        if (amountPaid == null || amountPaid <= 0) {
            throw new AuraHandledException('Payment amount must be greater than zero.');
        }
        if (paidDate == null || paidDate > Date.today()) {
            throw new AuraHandledException('Enter a valid payment date.');
        }

        Contribution__c contribution = [
            SELECT Id, Status__c, Amount_Due__c, Amount_Paid__c,
                   Paid_Date__c, Interest_Eligible__c,
                   Savings_Cycle__c,
                   Savings_Cycle__r.Interest_Period_End__c,
                   Savings_Cycle__r.Savings_Group__r.Admin__c
            FROM Contribution__c
            WHERE Id = :contributionId
            LIMIT 1
            FOR UPDATE
        ];

        assertGroupAdmin(contribution.Savings_Cycle__r.Savings_Group__r.Admin__c);

        if (contribution.Status__c == 'Paid') {
            throw new AuraHandledException('This contribution has already been paid.');
        }
        if (contribution.Status__c == 'Waived') {
            throw new AuraHandledException('A waived contribution cannot be paid.');
        }
        if (contribution.Amount_Due__c == null ||
            amountPaid != contribution.Amount_Due__c) {
            throw new AuraHandledException(
                'The payment must equal the full contribution amount.'
            );
        }

        Date interestEnd = contribution.Savings_Cycle__r.Interest_Period_End__c;

        contribution.Amount_Paid__c = amountPaid;
        contribution.Paid_Date__c = paidDate;
        contribution.Status__c = 'Paid';
        contribution.Interest_Eligible__c =
            interestEnd != null && paidDate <= interestEnd;

        Database.update(contribution, AccessLevel.SYSTEM_MODE);
    }

    public static void updateStatus(Id contributionId, String newStatus) {
        if (contributionId == null) {
            throw new AuraHandledException('A contribution ID is required.');
        }
        if (newStatus != 'Late' && newStatus != 'Waived') {
            throw new AuraHandledException(
                'This action only supports Late or Waived status.'
            );
        }

        Contribution__c contribution = [
            SELECT Id, Status__c, Amount_Paid__c, Paid_Date__c,
                   Interest_Eligible__c,
                   Savings_Cycle__r.Savings_Group__r.Admin__c
            FROM Contribution__c
            WHERE Id = :contributionId
            LIMIT 1
            FOR UPDATE
        ];

        assertGroupAdmin(contribution.Savings_Cycle__r.Savings_Group__r.Admin__c);

        if (contribution.Status__c == 'Paid') {
            throw new AuraHandledException(
                'A paid contribution cannot be changed to another status.'
            );
        }

        contribution.Status__c = newStatus;

        if (newStatus == 'Waived') {
            contribution.Amount_Paid__c = 0;
            contribution.Paid_Date__c = null;
            contribution.Interest_Eligible__c = false;
        }

        Database.update(contribution, AccessLevel.SYSTEM_MODE);
    }

    private static void assertGroupAdmin(Id adminId) {
        if (adminId == null || adminId != UserInfo.getUserId()) {
            throw new AuraHandledException(
                'You are not authorized to manage contributions for this group.'
            );
        }
    }
}
