public with sharing class WalletContributionPaymentService {

    @TestVisible
    private static Boolean failContributionUpdateForTest = false;

    public static Ledger_Entry__c payContribution(
        Id contributionId,
        Date paymentDate
    ) {
        if (contributionId == null) {
            throw new AuraHandledException(
                'A contribution is required.'
            );
        }

        if (paymentDate == null || paymentDate > Date.today()) {
            throw new AuraHandledException(
                'Enter a valid payment date.'
            );
        }

        Contribution__c contribution = [
            SELECT Id, Name, Status__c, Amount_Due__c, Amount_Paid__c,
                   Paid_Date__c, Interest_Eligible__c,
                   Savings_Cycle__c,
                   Savings_Cycle__r.Interest_Period_End__c,
                   Membership__r.Member__c,
                   Membership__r.Member__r.User__c
            FROM Contribution__c
            WHERE Id = :contributionId
            LIMIT 1
            FOR UPDATE
        ];

        if (contribution.Membership__r == null ||
            contribution.Membership__r.Member__c == null ||
            contribution.Membership__r.Member__r.User__c !=
                UserInfo.getUserId()) {
            throw new AuraHandledException(
                'You are not authorized to pay this contribution.'
            );
        }

        if (contribution.Status__c == 'Paid') {
            throw new AuraHandledException(
                'This contribution has already been paid.'
            );
        }

        if (contribution.Status__c != 'Pending' &&
            contribution.Status__c != 'Late') {
            throw new AuraHandledException(
                'Only Pending or Late contributions can be paid.'
            );
        }

        if (contribution.Amount_Due__c == null ||
            contribution.Amount_Due__c <= 0) {
            throw new AuraHandledException(
                'The contribution amount is invalid.'
            );
        }

        Wallet__c wallet = WalletService.getWalletForMember(
            contribution.Membership__r.Member__c
        );

        if (wallet == null) {
            throw new AuraHandledException(
                'You do not have an active wallet.'
            );
        }

        String reference = 'CONTRIB-' + String.valueOf(contribution.Id);

        // The ledger debit and contribution status update must succeed or fail
        // together. The savepoint also covers WalletLedgerService's wallet
        // balance snapshot update.
        Savepoint sp = Database.setSavepoint();

        try {
            Ledger_Entry__c entry = WalletLedgerService.debitContribution(
                wallet.Id,
                contribution.Amount_Due__c,
                reference,
                'Wallet payment for contribution ' + contribution.Name,
                contribution.Id
            );

            // Deterministic failure injection for the rollback regression test.
            if (Test.isRunningTest() && failContributionUpdateForTest) {
                throw new AuraHandledException(
                    'Simulated contribution update failure.'
                );
            }

            Date interestEnd =
                contribution.Savings_Cycle__r.Interest_Period_End__c;

            contribution.Amount_Paid__c = contribution.Amount_Due__c;
            contribution.Paid_Date__c = paymentDate;
            contribution.Status__c = 'Paid';
            contribution.Interest_Eligible__c =
                interestEnd != null && paymentDate <= interestEnd;

            Database.update(contribution, AccessLevel.SYSTEM_MODE);

            return entry;
        } catch (Exception ex) {
            Database.rollback(sp);
            throw ex;
        }
    }
}
